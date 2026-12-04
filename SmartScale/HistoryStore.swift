import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

struct MeasurementRecord: Codable, Identifiable {
    var id = UUID()
    var at: Date
    var weightKg: Double
    var impedance: Double?
    var bodyFatPercent: Double?
    var bmi: Double?
    /// 归属成员（全员视图按这个分）
    var memberID: UUID?
    var memberName: String?
}

@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var records: [MeasurementRecord] = []

    private let url: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("measurements.json")
    }()

    init() { load() }

    func load() {
        guard let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([MeasurementRecord].self, from: data) else { return }
        records = list.sorted { $0.at > $1.at }
    }

    func add(_ r: MeasurementRecord) {
        records.insert(r, at: 0)
        // 给小组件留一份最新值
        let d = UserDefaults(suiteName: "group.com.example.smartscale")
        d?.set(r.weightKg, forKey: "lastWeightKg")
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
        if let bf = r.bodyFatPercent { d?.set(bf, forKey: "lastBodyFat") }
        if records.count > 500 { records = Array(records.prefix(500)) }
        save()
    }

    func remove(ids: Set<UUID>) {
        records.removeAll { ids.contains($0.id) }
        save()
    }

    /// 合并导入：同一条记录（时间精确到分钟 + 体重相同）覆盖，不删除现有数据
    @discardableResult
    func merge(_ incoming: [MeasurementRecord]) -> Int {
        var byKey: [String: MeasurementRecord] = [:]
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm"
        for r in records + incoming {
            let key = df.string(from: r.at) + "|" + String(format: "%.2f", r.weightKg)
            byKey[key] = r
        }
        let merged = byKey.values.sorted { $0.at > $1.at }
        let added = merged.count - records.count
        records = merged
        save()
        return max(added, 0)
    }

    func removeAll() {
        records = []
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
