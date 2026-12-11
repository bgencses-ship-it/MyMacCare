import SwiftUI

// MARK: - Living Ambient Background (smooth drifting aurora orbs)
struct LiveAmbientBackground: View {
    let module: CareModule

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let driftX1 = cos(t * 0.28) * 0.14
            let driftY1 = sin(t * 0.22) * 0.12
            let driftX2 = sin(t * 0.21) * 0.15
            let driftY2 = cos(t * 0.26) * 0.12

            ZStack {
                LinearGradient(
                    colors: module.gradientColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                RadialGradient(
                    colors: [module.accentColor.opacity(0.32), module.accentColor.opacity(0.06), .clear],
                    center: UnitPoint(x: 0.80 + driftX1, y: 0.16 + driftY1),
                    startRadius: 12,
                    endRadius: 560
                )
                .blendMode(.screen)

                RadialGradient(
                    colors: [secondaryColor(for: module).opacity(0.22), .clear],
                    center: UnitPoint(x: 0.18 + driftX2, y: 0.84 + driftY2),
                    startRadius: 10,
                    endRadius: 480
                )
                .blendMode(.screen)
            }
            .animation(.easeInOut(duration: 0.55), value: module)
        }
    }

    private func secondaryColor(for module: CareModule) -> Color {
        switch module {
        case .smartCare: return Color(red: 0.36, green: 0.44, blue: 1.0)
        case .cleanup: return Color(red: 0.60, green: 0.28, blue: 0.96)
        case .cloudCleanup: return Color(red: 0.42, green: 0.40, blue: 1.0)
        case .largeFiles: return Color(red: 0.94, green: 0.30, blue: 0.56)
        case .protection: return Color(red: 0.18, green: 0.68, blue: 0.94)
        case .performance: return Color(red: 0.72, green: 0.38, blue: 0.98)
        case .spaceLens: return Color(red: 0.50, green: 0.36, blue: 0.98)
        case .applications: return Color(red: 0.94, green: 0.34, blue: 0.66)
        }
    }
}

// MARK: - Liquid Glass Card with Specular Top-Left Rim
struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat = 18
    var padding: CGFloat = 16
    var highlightColor: Color = .white
    let content: Content

    init(
        cornerRadius: CGFloat = 18,
        padding: CGFloat = 16,
        highlightColor: Color = .white,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.padding = padding
        self.highlightColor = highlightColor
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial.opacity(0.32))
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.095), .white.opacity(0.035)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [highlightColor.opacity(0.26), highlightColor.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: .black.opacity(0.22), radius: 14, y: 6)
    }
}

// MARK: - Interactive Hover Card Wrapper
struct HoverLiftModifier: ViewModifier {
    var accent: Color
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(hovering ? 1.018 : 1.0)
            .shadow(color: hovering ? accent.opacity(0.26) : .clear, radius: 18, y: 6)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: hovering)
            .onHover { hovering = $0 }
    }
}

extension View {
    func hoverLift(accent: Color = .white) -> some View {
        modifier(HoverLiftModifier(accent: accent))
    }
}

// MARK: - Subtle Row Hover Surface
struct HoverRowModifier: ViewModifier {
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(hovering ? Color.white.opacity(0.065) : Color.clear)
            )
            .animation(.easeOut(duration: 0.16), value: hovering)
            .onHover { hovering = $0 }
    }
}

extension View {
    func hoverRow() -> some View {
        modifier(HoverRowModifier())
    }
}

// MARK: - Animated Circular Ring Gauge
struct AnimatedRingGauge: View {
    let progress: Double
    let lineWidth: CGFloat
    let colors: [Color]

    var body: some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.10), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(min(1.0, max(0.02, progress))))
                .stroke(
                    LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.55, dampingFraction: 0.82), value: progress)
        }
    }
}

// MARK: - Animated Radar Scanning Indicator
struct ScanningRadarView: View {
    let title: String
    let accent: Color
    @State private var rotate = false
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(accent.opacity(0.22), lineWidth: 1.5)
                    .frame(width: 72, height: 72)
                    .scaleEffect(pulse ? 1.28 : 0.88)
                    .opacity(pulse ? 0.0 : 0.8)

                Circle()
                    .stroke(.white.opacity(0.12), lineWidth: 3)
                    .frame(width: 54, height: 54)

                Circle()
                    .trim(from: 0, to: 0.32)
                    .stroke(
                        AngularGradient(
                            colors: [accent.opacity(0.05), accent],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                    )
                    .frame(width: 54, height: 54)
                    .rotationEffect(.degrees(rotate ? 360 : 0))

                Image(systemName: "sparkles")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(accent)
            }
            .onAppear {
                withAnimation(.linear(duration: 1.05).repeatForever(autoreverses: false)) {
                    rotate = true
                }
                withAnimation(.easeOut(duration: 1.35).repeatForever(autoreverses: false)) {
                    pulse = true
                }
            }

            Text(title)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.78))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
    }
}

// MARK: - Animated Pill Tab Button
struct AnimatedFilterPill: View {
    let title: String
    var detail: String? = nil
    let isActive: Bool
    let accent: Color
    let namespace: Namespace.ID
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                if let detail {
                    Text(detail)
                        .font(.system(size: 11))
                        .opacity(isActive ? 0.92 : 0.65)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background {
                if isActive {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [accent, accent.opacity(0.72)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .matchedGeometryEffect(id: "activeFilterPill", in: namespace)
                        .shadow(color: accent.opacity(0.4), radius: 8, y: 2)
                } else {
                    Capsule()
                        .fill(.white.opacity(hovering ? 0.14 : 0.08))
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.spring(response: 0.3, dampingFraction: 0.78), value: isActive)
    }
}
