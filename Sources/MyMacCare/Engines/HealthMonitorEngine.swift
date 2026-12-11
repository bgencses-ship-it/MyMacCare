import Foundation
import Darwin
import IOKit.ps

final class HealthMonitorEngine {
    private var previousCPUInfo: (user: UInt32, system: UInt32, idle: UInt32, nice: UInt32)?
    private var previousNetBytes: (inBytes: UInt64, outBytes: UInt64, time: Date)?

    func sampleSnapshot() -> HealthSnapshot {
        let cpu = sampleCPU()
        let mem = sampleMemory()
        let disk = sampleDisk()
        let batt = sampleBattery()
        let net = sampleNetworkSpeed()
        let procs = sampleProcesses()

        var score = 100
        if mem.usedPercent > 85 { score -= 20 } else if mem.usedPercent > 75 { score -= 10 }
        if disk.usedPercent > 90 { score -= 25 } else if disk.usedPercent > 80 { score -= 12 }
        if cpu > 85 { score -= 15 }
        score = max(0, min(100, score))

        let ver = ProcessInfo.processInfo.operatingSystemVersion
        return HealthSnapshot(
            timestamp: Date(),
            hostname: ProcessInfo.processInfo.hostName,
            osVersion: "macOS \(ver.majorVersion).\(ver.minorVersion).\(ver.patchVersion)",
            uptimeHours: Int(ProcessInfo.processInfo.systemUptime / 3600),
            healthScore: score,
            cpuUsagePercent: cpu,
            cpuCores: ProcessInfo.processInfo.processorCount,
            ramUsedBytes: mem.used,
            ramTotalBytes: mem.total,
            ramWiredBytes: mem.wired,
            ramCompressedBytes: mem.compressed,
            ramUsedPercent: mem.usedPercent,
            diskUsedBytes: disk.used,
            diskTotalBytes: disk.total,
            diskAvailableBytes: disk.available,
            diskUsedPercent: disk.usedPercent,
            batteryPresent: batt.present,
            batteryPercent: batt.percent,
            batteryState: batt.state,
            downloadBytesPerSec: net.downloadBps,
            uploadBytesPerSec: net.uploadBps,
            totalProcesses: procs.total,
            topCPU: procs.topCPU,
            topMemory: procs.topMem
        )
    }

    private func sampleNetworkSpeed() -> (downloadBps: Double, uploadBps: Double) {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let first = ifaddrPtr else { return (0, 0) }
        defer { freeifaddrs(ifaddrPtr) }

        var totalIn: UInt64 = 0
        var totalOut: UInt64 = 0
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let ptr = cursor {
            let ifa = ptr.pointee
            if let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK),
               let namePtr = ifa.ifa_name,
               let dataPtr = ifa.ifa_data {
                let name = String(cString: namePtr)
                if name.hasPrefix("en") {
                    let data = dataPtr.assumingMemoryBound(to: if_data.self).pointee
                    totalIn &+= UInt64(data.ifi_ibytes)
                    totalOut &+= UInt64(data.ifi_obytes)
                }
            }
            cursor = ifa.ifa_next
        }

        let now = Date()
        defer { previousNetBytes = (totalIn, totalOut, now) }
        guard let prev = previousNetBytes else { return (0, 0) }
        let dt = now.timeIntervalSince(prev.time)
        guard dt > 0.2 else { return (0, 0) }
        let dIn = totalIn >= prev.inBytes ? Double(totalIn - prev.inBytes) / dt : 0
        let dOut = totalOut >= prev.outBytes ? Double(totalOut - prev.outBytes) / dt : 0
        return (dIn, dOut)
    }

    private func sampleCPU() -> Double {
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        var cpuInfo = host_cpu_load_info_data_t()
        let result = withUnsafeMutablePointer(to: &cpuInfo) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }

        let user = cpuInfo.cpu_ticks.0
        let sys = cpuInfo.cpu_ticks.1
        let idle = cpuInfo.cpu_ticks.2
        let nice = cpuInfo.cpu_ticks.3

        defer { previousCPUInfo = (user, sys, idle, nice) }

        guard let prev = previousCPUInfo else {
            let total = Double(user &+ sys &+ idle &+ nice)
            guard total > 0 else { return 0 }
            return min(100, max(0, (Double(user &+ sys &+ nice) / total) * 100.0))
        }

        let dUser = Double(user &- prev.user)
        let dSys = Double(sys &- prev.system)
        let dIdle = Double(idle &- prev.idle)
        let dNice = Double(nice &- prev.nice)
        let total = dUser + dSys + dIdle + dNice
        guard total > 0 else { return 0 }
        return min(100, max(0, ((dUser + dSys + dNice) / total) * 100.0))
    }

    private func sampleMemory() -> (total: UInt64, used: UInt64, wired: UInt64, compressed: UInt64, usedPercent: Double) {
        let total = ProcessInfo.processInfo.physicalMemory
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        var vmStats = vm_statistics64_data_t()
        let result = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return (total, 0, 0, 0, 0)
        }

        let pageSize = UInt64(max(4096, Int(getpagesize())))
        let active = UInt64(vmStats.active_count) * pageSize
        let wired = UInt64(vmStats.wire_count) * pageSize
        let compressed = UInt64(vmStats.compressor_page_count) * pageSize
        let used = min(total, active &+ wired &+ compressed)
        let pct = total > 0 ? (Double(used) / Double(total)) * 100.0 : 0
        return (total, used, wired, compressed, pct)
    }

    private func sampleDisk() -> (total: UInt64, used: UInt64, available: UInt64, usedPercent: Double) {
        let rootURL = URL(fileURLWithPath: "/")
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]
        guard let values = try? rootURL.resourceValues(forKeys: keys),
              let totalInt = values.volumeTotalCapacity else {
            return (0, 0, 0, 0)
        }
        let total = UInt64(max(0, totalInt))
        let availInt = values.volumeAvailableCapacityForImportantUsage ?? Int64(values.volumeAvailableCapacity ?? 0)
        let avail = UInt64(max(0, availInt))
        let used = total > avail ? total - avail : 0
        let pct = total > 0 ? (Double(used) / Double(total)) * 100.0 : 0
        return (total, used, avail, pct)
    }

    private func sampleBattery() -> (present: Bool, percent: Int?, state: String) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef],
              let first = list.first,
              let desc = IOPSGetPowerSourceDescription(info, first)?.takeUnretainedValue() as? [String: Any] else {
            return (false, nil, "AC Power")
        }
        let cur = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 0
        let maxCap = max(1, desc[kIOPSMaxCapacityKey as String] as? Int ?? 100)
        let pct = min(100, max(0, Int((Double(cur) / Double(maxCap)) * 100.0)))
        let isCharging = (desc[kIOPSIsChargingKey as String] as? Bool) ?? false
        let source = (desc[kIOPSPowerSourceStateKey as String] as? String) ?? "Battery"
        let state = isCharging ? "Charging (\(source))" : source
        return (true, pct, state)
    }

    private func sampleProcesses() -> (total: Int, topCPU: [ProcessSample], topMem: [ProcessSample]) {
        let res = SafeFileOps.runCommand("/bin/ps", arguments: ["-axo", "pid=,pcpu=,rss=,comm="])
        guard res.exitCode == 0 else { return (0, [], []) }

        var samples: [ProcessSample] = []
        for rawLine in res.stdout.split(separator: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            let parts = line.split(maxSplits: 3, omittingEmptySubsequences: true, whereSeparator: { $0.isWhitespace })
            guard parts.count == 4,
                  let pid = Int32(parts[0]),
                  let cpu = Double(parts[1]),
                  let rssKB = UInt64(parts[2]) else { continue }
            let cmd = String(parts[3])
            let name = URL(fileURLWithPath: cmd).lastPathComponent
            samples.append(ProcessSample(
                id: pid,
                pid: pid,
                name: name.isEmpty ? cmd : name,
                command: cmd,
                cpuPercent: cpu,
                rssBytes: rssKB * 1024
            ))
        }

        let topCPU = samples.sorted { $0.cpuPercent > $1.cpuPercent }.prefix(10)
        let topMem = samples.sorted { $0.rssBytes > $1.rssBytes }.prefix(10)
        return (samples.count, Array(topCPU), Array(topMem))
    }
}
