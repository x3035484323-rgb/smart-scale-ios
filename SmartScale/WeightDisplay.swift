import SwiftUI

/// 大号体重数字：读数变化时数字滚动，锁定后变色 + 轻微弹一下
struct WeightDisplay: View {
    let weight: Double?
    let locked: Bool

    private var text: String {
        guard let weight else { return "--.--" }
        return String(format: "%.2f", weight)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(text)
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(value: weight ?? 0))
                .animation(.snappy(duration: 0.18), value: weight)
                .foregroundStyle(locked ? Color.green : Color.primary)
                .scaleEffect(locked ? 1.0 : 0.985)
                .animation(.spring(response: 0.35, dampingFraction: 0.6), value: locked)

            Text("kg")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(weight == nil ? "还没有读数" : "\(text) 公斤")
    }
}
