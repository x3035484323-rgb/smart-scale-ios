import SwiftUI
import Charts

struct HistoryView: View {
    @ObservedObject var scale: ScaleManager
    @ObservedObject var history: HistoryStore
    @StateObject private var profileStore = ProfileStore()
    @StateObject private var memberStore = MemberStore()

    @State private var rangeDays: Int = 30
    /// nil = 全部成员
    @State private var filterMember: UUID? = nil

    private var memberColors: [UUID: Color] {
        let palette: [Color] = [.blue, .green, .orange, .purple, .pink, .teal]
        var map: [UUID: Color] = [:]
        for (i, m) in memberStore.members.enumerated() {
            map[m.id] = palette[i % palette.count]
        }
        return map
    }

    private var filtered: [MeasurementRecord] {
        var list = history.records
        if rangeDays > 0 {
            let from = Calendar.current.date(byAdding: .day, value: -rangeDays, to: Date()) ?? Date()
            list = list.filter { $0.at >= from }
        }
        if let id = filterMember {
            list = list.filter { $0.memberID == id }
        }
        return list
    }

    private var recent: [MeasurementRecord] { Array(filtered.prefix(60).reversed()) }

    private var bmiBand: ClosedRange<Double> { 18.5...23.9 }

    private var activeMember: Member? {
        guard let id = filterMember else { return nil }
        return memberStore.members.first { $0.id == id }
    }

    var body: some View {
        NavigationStack {
            List {
                if history.records.isEmpty {
                    Text("还没有记录，称一次再保存吧").foregroundStyle(.secondary)
                } else {
                    Section {
                        Picker("时间范围", selection: $rangeDays) {
                            Text("近一周").tag(7)
                            Text("近一月").tag(30)
                            Text("近90天").tag(90)
                            Text("近半年").tag(180)
                            Text("全部").tag(0)
                        }
                        .pickerStyle(.segmented)
                    }

                    Section("成员") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                memberChip(nil, "全部成员")
                                ForEach(memberStore.members) { m in
                                    memberChip(m.id, m.name)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    Section("当前状态") {
                        Text(summaryLine).font(.subheadline)
                        if let latest = filtered.first, let bmi = latest.bmi {
                            Text(bmiSentence(bmi)).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }

                    Section("体重趋势") {
                        Chart {
                            ForEach(recent) { r in
                                LineMark(x: .value("时间", r.at), y: .value("体重", r.weightKg))
                                    .foregroundStyle(by: .value("成员", r.memberName ?? "本人"))
                                    .interpolationMethod(.catmullRom)
                                PointMark(x: .value("时间", r.at), y: .value("体重", r.weightKg))
                                    .foregroundStyle(by: .value("成员", r.memberName ?? "本人"))
                                    .symbolSize(28)
                            }
                        }
                        .frame(height: 190)
                        .chartYScale(domain: weightDomain)
                    }

                    Section("BMI 与标准线") {
                        Chart {
                            RuleMark(y: .value("上限", bmiBand.upperBound))
                                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                                .foregroundStyle(.green.opacity(0.7))
                            RuleMark(y: .value("下限", bmiBand.lowerBound))
                                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                                .foregroundStyle(.green.opacity(0.7))
                            ForEach(recent.filter { $0.bmi != nil }) { r in
                                LineMark(x: .value("时间", r.at), y: .value("BMI", r.bmi!))
                                    .interpolationMethod(.catmullRom)
                            }
                        }
                        .frame(height: 190)
                    }

                    Section("历史（左滑删除）") {
                        ForEach(filtered) { r in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    if let id = r.memberID, let c = memberColors[id] {
                                        Circle().fill(c).frame(width: 7, height: 7)
                                    }
                                    Text(r.memberName ?? "本人").font(.caption).foregroundStyle(.secondary)
                                    Text(String(format: "%.2f kg", r.weightKg)).monospacedDigit()
                                    if let bmi = r.bmi {
                                        Text(bmiTag(bmi))
                                            .font(.caption2)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(tagColor(bmi).opacity(0.15), in: Capsule())
                                            .foregroundStyle(tagColor(bmi))
                                    }
                                    Spacer()
                                    Text(r.at, format: .dateTime.month().day().hour().minute())
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                if let bf = r.bodyFatPercent {
                                    HStack(spacing: 4) {
                                        Text(String(format: "体脂 %.1f%%", bf))
                                            .font(.caption).foregroundStyle(.secondary)
                                        Text(bodyFatTag(bf))
                                            .font(.caption2)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(bodyFatColor(bf).opacity(0.15), in: Capsule())
                                            .foregroundStyle(bodyFatColor(bf))
                                    }
                                }
                            }
                        }
                        .onDelete { indexSet in
                            let ids = indexSet.map { filtered[$0].id }
                            history.remove(ids: Set(ids))
                        }
                    }
                }
            }
            .navigationTitle("趋势")
            .toolbar {
                if !history.records.isEmpty {
                    Button("清空", role: .destructive) { history.removeAll() }
                }
            }
        }
    }

    private func memberChip(_ id: UUID?, _ title: String) -> some View {
        Button {
            filterMember = id
        } label: {
            HStack(spacing: 5) {
                if let id, let c = memberColors[id] {
                    Circle().fill(c).frame(width: 7, height: 7)
                }
                Text(title).font(.caption)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(filterMember == id ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.12),
                        in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 文案

    private var heightForCalc: Double {
        activeMember?.heightCm ?? memberStore.active?.heightCm ?? profileStore.profile.heightCm
    }

    private var summaryLine: String {
        guard let w = filtered.first?.weightKg else { return "这个范围里还没有记录" }
        let delta = w - (filtered.last?.weightKg ?? w)
        let trend: String
        if abs(delta) < 0.3 {
            trend = "处于平稳波动区间（±0.3kg 内），维持良好"
        } else if delta < 0 {
            trend = String(format: "较期初下降 %.1fkg", abs(delta))
        } else {
            trend = String(format: "较期初上升 %.1fkg", delta)
        }
        let h = heightForCalc / 100
        let lo = (bmiBand.lowerBound * h * h).rounded()
        let hi = (bmiBand.upperBound * h * h).rounded()
        return String(format: "当前体重 %.2fkg，%@。理想体重参考：%.0f–%.0fkg。", w, trend, lo, hi)
    }

    private func bmiSentence(_ bmi: Double) -> String {
        String(format: "当前 BMI %.1f，%@。中国成人标准推荐的 BMI 范围为 18.5–23.9。", bmi, bmiTag(bmi))
    }

    private func bmiTag(_ bmi: Double) -> String {
        switch bmi {
        case ..<18.5: return "偏瘦"
        case 18.5..<24: return "正常"
        case 24..<28: return "超重"
        default: return "肥胖"
        }
    }

    private func tagColor(_ bmi: Double) -> Color {
        switch bmi {
        case ..<18.5: return .blue
        case 18.5..<24: return .green
        case 24..<28: return .orange
        default: return .red
        }
    }

    private func bodyFatTag(_ v: Double) -> String {
        let male = activeMember?.male ?? profileStore.profile.male
        let band = male ? 10.0...20.0 : 18.0...28.0
        if v < band.lowerBound { return "偏低" }
        if v > band.upperBound { return "偏高" }
        return "标准"
    }

    private func bodyFatColor(_ v: Double) -> Color {
        bodyFatTag(v) == "标准" ? .green : .orange
    }

    private var weightDomain: ClosedRange<Double> {
        let values = recent.map(\.weightKg)
        let lo = (values.min() ?? 50) - 2
        let hi = (values.max() ?? 80) + 2
        return lo < hi ? lo...hi : 40...100
    }
}
