import SwiftUI

struct MeasureView: View {
    @ObservedObject var scale: ScaleManager
    @ObservedObject var history: HistoryStore
    @StateObject private var profileStore = ProfileStore()
    @StateObject private var memberStore = MemberStore()
    @State private var confirmMember: Member?
    @State private var pendingWeight: Double?
    @State private var showAllDevices = false
    @State private var saved = false
    @State private var healthOK = false
    @State private var autoHint = ""
    @AppStorage("autoSaveOnLock") private var autoSave = true
    @State private var lastSavedLock: Double = 0

    private var person: (heightCm: Double, age: Int, male: Bool) {
        if let m = memberStore.active {
            return (m.heightCm, m.age, m.male)
        }
        let p = profileStore.profile
        return (p.heightCm, p.age, p.male)
    }

    private var metrics: BodyMetrics? {
        guard let w = scale.weightKg else { return nil }
        let p = profileStore.profile
        let person = self.person
        return BodyMetrics.compute(weightKg: w,
                                   heightCm: person.heightCm,
                                   age: person.age,
                                   male: person.male,
                                   impedance: scale.impedance,
                                   algorithm: p.useImpedance ? .commercial : .academic,
                                   bodyFatOffset: p.bodyFatOffset)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 8) {
                        GlowWeightView(weight: scale.weightKg,
                                       locked: scale.phase == .locked,
                                       measuring: scale.phase == .measuring || scale.phase == .stable)
                            .frame(height: 240)
                        Text(scale.phase.text)
                            .font(.subheadline)
                            .foregroundStyle(scale.phase == .locked ? .green : .secondary)
                            .contentTransition(.opacity)
                            .animation(.easeInOut(duration: 0.25), value: scale.phase)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .animation(.spring(response: 0.45, dampingFraction: 0.78), value: scale.phase)
                    .offset(y: scale.phase == .locked ? -8 : 0)
                    .animation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.42), value: scale.phase)
                    .sensoryFeedback(.success, trigger: scale.phase) { _, new in new == .locked }
                }

                Section {
                    HStack {
                        NavigationLink {
                            MemberView(store: memberStore)
                        } label: {
                            Label(memberStore.active?.name ?? "全员智能匹配", systemImage: "person.2")
                                .font(.subheadline)
                        }
                    }
                }

                Section {
                    HStack {
                        PhasePill(text: scale.phase.text, active: scale.phase == .measuring || scale.phase == .stable)
                        Spacer()
                    }
                }
                .listRowBackground(Color.clear)

                Section("设备") {
                    if scale.devices.isEmpty {
                        Button(scale.phase == .scanning ? "扫描中…" : "开始扫描") { scale.start() }
                    } else {
                        ForEach(scale.devices, id: \.identifier) { d in
                            Button(scale.deviceNames[d.identifier] ?? d.name ?? "未知设备") {
                                scale.connect(d)
                            }
                        }
                        Button("取消") { scale.stop() }
                    }
                    Toggle("显示所有蓝牙设备（调试）", isOn: $showAllDevices)
                        .onChange(of: showAllDevices) { _, on in
                            scale.showAll = on
                            scale.devices = []
                            scale.start()
                        }
                    if scale.phase == .locked {
                        Button("再称一次") { scale.reset() }
                    }
                }

                if let m = metrics {
                    Section("本次体成分") {
                        metricLink("BMI", MetricKind.bmi, String(format: "%.1f", m.bmi),
                                   MetricsGuide.label(value: m.bmi, band: MetricsGuide.bmi(m.bmi)), m)
                        metricLink("体脂率", MetricKind.bodyFat, String(format: "%.1f%%", m.bodyFatPercent),
                                   MetricsGuide.label(value: m.bodyFatPercent,
                                                      band: MetricsGuide.bodyFat(m.bodyFatPercent, male: profileStore.profile.male)), m)
                        metricLink("体水分", MetricKind.water, String(format: "%.1f%%", m.waterPercent),
                                   MetricsGuide.label(value: m.waterPercent,
                                                      band: MetricsGuide.water(m.waterPercent, male: profileStore.profile.male)), m)
                        metricLink("肌肉量", MetricKind.muscle, String(format: "%.1f kg", m.muscleKg),
                                   MetricsGuide.label(value: m.muscleKg,
                                                      band: MetricsGuide.muscle(m.muscleKg, weight: m.weightKg, male: profileStore.profile.male)), m)
                        metricLink("蛋白质", MetricKind.protein, String(format: "%.1f%%", m.proteinPercent),
                                   MetricsGuide.label(value: m.proteinPercent, band: MetricsGuide.protein(m.proteinPercent)), m)
                        metricLink("骨量", MetricKind.bone, String(format: "%.1f kg", m.boneKg),
                                   MetricsGuide.label(value: m.boneKg,
                                                      band: MetricsGuide.bone(m.boneKg, male: profileStore.profile.male)), m)
                        if let z = m.impedance {
                            HStack { Text("生物电阻抗"); Spacer(); Text("\(Int(z)) Ω").foregroundStyle(.secondary) }
                        }
                    }
                    .fadeSlide(metrics != nil, delay: 0.05)
                    let rating = PhysiqueRating.evaluate(m, male: profileStore.profile.male)
                    Section("体型判定") {
                        HStack {
                            Text(rating.name).font(.headline)
                            Spacer()
                            Text("体脂\(rating.fat.rawValue) · 肌肉\(rating.muscle.rawValue)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Text(rating.note).font(.subheadline).foregroundStyle(.secondary)
                        NavigationLink("查看 9 种体型判定标准") {
                            PhysiqueGuideView()
                        }
                        .font(.subheadline)
                    }

                    let analysis = BodyAnalysis.make(from: m,
                                                     heightCm: profileStore.profile.heightCm,
                                                     male: profileStore.profile.male)
                    Section("综合数据分析") {
                        if analysis.focus.isEmpty {
                            Text("六项指标都在推荐范围内").font(.subheadline).foregroundStyle(.green)
                        } else {
                            Text("需要关注：" + analysis.focus.joined(separator: "、"))
                                .font(.subheadline)
                                .foregroundStyle(.orange)
                        }
                        ForEach(analysis.items, id: \.title) { item in
                            HStack {
                                Text(item.title)
                                Spacer()
                                Text(String(format: "%.1f", item.value)).monospacedDigit()
                                Text(item.state)
                                    .font(.caption2)
                                    .foregroundStyle(color(for: item.state))
                            }
                        }
                    }

                    Section("运动建议") {
                        ForEach(analysis.exercise, id: \.self) { Text("· " + $0).font(.subheadline) }
                    }

                    Section("饮食建议") {
                        ForEach(analysis.diet, id: \.self) { Text("· " + $0).font(.subheadline) }
                    }

                    Section {
                        Button("保存这次记录") {
                            history.add(MeasurementRecord(at: Date(),
                                                          weightKg: m.weightKg,
                                                          impedance: m.impedance,
                                                          bodyFatPercent: m.bodyFatPercent,
                                                          bmi: m.bmi,
                                                          memberID: memberStore.active?.id,
                                                          memberName: memberStore.active?.name))
                            saved = true
                        }
                        Toggle("称完自动写入苹果健康", isOn: $autoSave)
                        if !healthOK {
                            Text("还没授权健康，去「我的」里点一下")
                                .font(.caption).foregroundStyle(.orange)
                        }
                        if saved { Text("已保存").foregroundStyle(.secondary) }
                        if !autoHint.isEmpty { Text(autoHint).font(.caption).foregroundStyle(.green) }
                    }
                }
            }
            .navigationTitle("体重秤")
            // 启动时不请求健康权限：免费签名会被剥掉 HealthKit entitlement，一请求就闪退
            .onAppear {
                scale.profileChannel = profileStore.profile.adcChannel
            }
            .confirmationDialog("这次读数跟记录差得多，确认是谁吗？",
                                isPresented: Binding(get: { confirmMember != nil },
                                                     set: { if !$0 { confirmMember = nil } })) {
                ForEach(memberStore.members) { m in
                    Button(m.name) {
                        if let w = pendingWeight { memberStore.updateWeight(w, for: m.id) }
                        confirmMember = nil
                        pendingWeight = nil
                    }
                }
                Button("先不归属", role: .cancel) {
                    confirmMember = nil
                    pendingWeight = nil
                }
            }
            .onChange(of: scale.phase) { _, newPhase in
                guard newPhase == .locked else { return }
                if let w = scale.weightKg, memberStore.activeID == nil {
                    let result = memberStore.match(weightKg: w)
                    if let m = result.member {
                        memberStore.updateWeight(w, for: m.id)
                    } else if result.gap > 5, let first = memberStore.members.first {
                        pendingWeight = w
                        confirmMember = first
                    }
                } else if let w = scale.weightKg, let id = memberStore.activeID {
                    memberStore.updateWeight(w, for: id)
                }
                guard autoSave, healthOK else { return }   // healthOK 只有手动授权成功才为 true
                guard let w = scale.weightKg, abs(w - lastSavedLock) > 0.001 else { return }
                lastSavedLock = w

                // 苹果健康只有「手机主人」一个人：只有本人（或未设成员）才写入
                let matchedIsOwner: Bool
                if let active = memberStore.active {
                    matchedIsOwner = active.isOwner
                } else {
                    matchedIsOwner = memberStore.members.count <= 1
                }

                Task {
                    let m = metrics
                    if matchedIsOwner && HealthStore.entitled {
                        await HealthStore.shared.save(weightKg: w, bodyFatPercent: m?.bodyFatPercent)
                    }
                    history.add(MeasurementRecord(at: Date(),
                                                  weightKg: w,
                                                  impedance: m?.impedance,
                                                  bodyFatPercent: m?.bodyFatPercent,
                                                  bmi: m?.bmi,
                                                  memberID: memberStore.active?.id,
                                                  memberName: memberStore.active?.name))
                    autoHint = "已自动写入健康"
                }
            }
        }
    }

    @ViewBuilder
    private func metricLink(_ title: String, _ kind: MetricKind, _ value: String,
                            _ label: (String, Bool), _ m: BodyMetrics) -> some View {
        NavigationLink {
            MetricDetailView(kind: kind,
                             value: metricValue(kind, m),
                             male: profileStore.profile.male,
                             weightKg: m.weightKg)
        } label: {
            HStack {
                Text(title)
                Spacer()
                Text(value).monospacedDigit()
                Text(label.0)
                    .font(.caption)
                    .foregroundStyle(label.1 ? .green : .orange)
            }
        }
    }

    private func color(for state: String) -> Color {
        switch state {
        case "偏低": return .blue
        case "偏高": return .orange
        default: return .green
        }
    }

    private func metricValue(_ kind: MetricKind, _ m: BodyMetrics) -> Double {
        switch kind {
        case .bmi: return m.bmi
        case .bodyFat: return m.bodyFatPercent
        case .water: return m.waterPercent
        case .muscle: return m.muscleKg
        case .protein: return m.proteinPercent
        case .bone: return m.boneKg
        }
    }
}
