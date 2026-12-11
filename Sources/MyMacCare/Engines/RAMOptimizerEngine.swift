import Foundation
import Darwin

struct RAMFreeResult {
    let beforeUsedBytes: UInt64
    let afterUsedBytes: UInt64
    let freedBytes: UInt64
    let usedAdminPurge: Bool
    let errorMessage: String?
}

enum RAMOptimizerEngine {
    /// Safely reclaims inactive file/app caches in user space (bounded memory pressure pass, no password required)
    /// or runs native macOS `/usr/sbin/purge` when `deepAdminPurge` is explicitly requested.
    static func freeUpRAM(engine: HealthMonitorEngine, deepAdminPurge: Bool) -> RAMFreeResult {
        let before = engine.sampleSnapshot().ramUsedBytes

        if deepAdminPurge {
            let res = SafeFileOps.runCommand(
                "/usr/bin/osascript",
                arguments: ["-e", "do shell script \"/usr/sbin/purge\" with administrator privileges"]
            )
            usleep(350_000)
            let after = engine.sampleSnapshot().ramUsedBytes
            let freed = before > after ? before - after : 0
            let errMsg = res.exitCode == 0 ? nil : (res.stderr.isEmpty ? "Cancelled or authorization declined." : res.stderr.trimmingCharacters(in: .whitespacesAndNewlines))
            return RAMFreeResult(
                beforeUsedBytes: before,
                afterUsedBytes: after,
                freedBytes: freed,
                usedAdminPurge: true,
                errorMessage: errMsg
            )
        }

        // Quick safe user-space pass: flush dirty filesystem buffers + brief bounded pressure pulse
        sync()
        let total = ProcessInfo.processInfo.physicalMemory
        let targetPulse = min(UInt64(768 * 1024 * 1024), total / 10)
        let chunkSize = 32 * 1024 * 1024 // 32 MB chunks
        let chunkCount = Int(targetPulse / UInt64(chunkSize))
        var buffers: [UnsafeMutableRawPointer] = []
        buffers.reserveCapacity(chunkCount)

        for _ in 0..<chunkCount {
            if let ptr = malloc(chunkSize) {
                memset(ptr, 0, chunkSize)
                buffers.append(ptr)
            }
        }
        usleep(120_000)
        for ptr in buffers {
            free(ptr)
        }
        buffers.removeAll()
        usleep(280_000)

        let after = engine.sampleSnapshot().ramUsedBytes
        let freed = before > after ? before - after : 0
        return RAMFreeResult(
            beforeUsedBytes: before,
            afterUsedBytes: after,
            freedBytes: freed,
            usedAdminPurge: false,
            errorMessage: nil
        )
    }
}
