import SwiftUI

// MARK: - 页面切换动画（渐入 + 上浮）

struct FadeSlide: ViewModifier {
    let active: Bool
    var delay: Double = 0

    func body(content: Content) -> some View {
        content
            .opacity(active ? 1 : 0)
            .offset(y: active ? 0 : 12)
            .animation(.spring(response: 0.5, dampingFraction: 0.82).delay(delay), value: active)
    }
}

extension View {
    func fadeSlide(_ active: Bool, delay: Double = 0) -> some View {
        modifier(FadeSlide(active: active, delay: delay))
    }
}

// MARK: - 指标卡片（按压回弹 + 高亮）

struct MetricTile: View {
    let title: String
    let value: String
    let label: String
    let ok: Bool
    @State private var pressed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(label)
                .font(.caption2)
                .foregroundStyle(ok ? .green : .orange)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(ok ? Color.green.opacity(0.25) : Color.orange.opacity(0.25), lineWidth: 1)
        )
        .scaleEffect(pressed ? 0.96 : 1)
        .animation(.spring(response: 0.28, dampingFraction: 0.6), value: pressed)
        .onLongPressGesture(minimumDuration: 0, pressing: { pressed = $0 }, perform: {})
    }
}

// MARK: - 状态胶囊（呼吸感）

struct PhasePill: View {
    let text: String
    let active: Bool
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(active ? Color.green : Color.secondary)
                .frame(width: 7, height: 7)
                .scaleEffect(pulse && active ? 1.6 : 1)
                .opacity(pulse && active ? 0.6 : 1)
            Text(text).font(.caption)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.thinMaterial, in: Capsule())
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}
