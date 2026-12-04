import SwiftUI

/// 光晕 + 细环 + 数字，三者共用同一容器，保证同心
struct GlowWeightView: View {
    let weight: Double?
    let locked: Bool
    let measuring: Bool

    @State private var drift = false

    private var glowOpacity: Double { measuring ? 0.16 : 0.11 }
    private var cycle: Double { measuring ? 6.2 : 11.0 }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                // 外层柔光
                Circle()
                    .fill(
                        RadialGradient(colors: [Color.accentColor.opacity(glowOpacity), .clear],
                                       center: .center,
                                       startRadius: side * 0.05,
                                       endRadius: side * 0.48)
                    )
                    .frame(width: side, height: side)
                    .offset(x: drift ? side * 0.02 : -side * 0.02,
                            y: drift ? -side * 0.015 : side * 0.015)
                    .blur(radius: side * 0.06)

                // 青色副光
                Circle()
                    .fill(
                        RadialGradient(colors: [Color.cyan.opacity(glowOpacity * 0.7), .clear],
                                       center: .center,
                                       startRadius: side * 0.03,
                                       endRadius: side * 0.36)
                    )
                    .frame(width: side * 0.8, height: side * 0.8)
                    .offset(x: drift ? -side * 0.03 : side * 0.03,
                            y: drift ? side * 0.02 : -side * 0.02)
                    .blur(radius: side * 0.08)

                // 细环
                Circle()
                    .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
                    .frame(width: side * 0.72, height: side * 0.72)

                // 数字
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(weight.map { String(format: "%.2f", $0) } ?? "--.--")
                        .font(.system(size: side * 0.20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: weight ?? 0))
                        .animation(.snappy(duration: 0.18), value: weight)
                        .foregroundStyle(locked ? Color.green : Color.primary)
                    Text("kg")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onAppear { startDrift() }
        .onChange(of: measuring) { _, _ in startDrift() }
    }

    private func startDrift() {
        drift = false
        withAnimation(.easeInOut(duration: cycle).repeatForever(autoreverses: true)) {
            drift = true
        }
    }
}
