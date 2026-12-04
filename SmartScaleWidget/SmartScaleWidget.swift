import WidgetKit
import SwiftUI

// 说明：
// 1. Xcode 里 File → New → Target → Widget Extension，名字 SmartScaleWidget
// 2. 主 App 与 Widget 都打开 App Groups（例如 group.com.example.smartscale）
// 3. 把本文件加到 Widget target，把下面的 App Group id 改成你自己的

private let appGroup = "group.com.example.smartscale"

struct WeightEntry: TimelineEntry {
    let date: Date
    let weightKg: Double?
    let bodyFat: Double?
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> WeightEntry {
        WeightEntry(date: Date(), weightKg: 72.1, bodyFat: 30.4)
    }

    func getSnapshot(in context: Context, completion: @escaping (WeightEntry) -> Void) {
        completion(load())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeightEntry>) -> Void) {
        let entry = load()
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    /// 从 App Group 里读主 App 写的最新一条
    private func load() -> WeightEntry {
        let defaults = UserDefaults(suiteName: appGroup)
        let w = defaults?.double(forKey: "lastWeightKg") ?? 0
        let f = defaults?.double(forKey: "lastBodyFat")
        return WeightEntry(date: Date(),
                           weightKg: w > 0 ? w : nil,
                           bodyFat: (f ?? 0) > 0 ? f : nil)
    }
}

struct SmartScaleWidgetEntryView: View {
    var entry: WeightEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("最近一次").font(.caption).foregroundStyle(.secondary)
            if let w = entry.weightKg {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(String(format: "%.2f", w))
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("kg").font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text("还没记录").font(.headline)
            }
            if let f = entry.bodyFat {
                Text(String(format: "体脂 %.1f%%", f)).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

@main
struct SmartScaleWidget: Widget {
    let kind = "SmartScaleWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            SmartScaleWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("体脂秤")
        .description("看一眼最近一次的体重和体脂。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
