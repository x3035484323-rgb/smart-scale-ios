import SwiftUI

struct ProfileView: View {
    @ObservedObject var scale: ScaleManager
    @StateObject private var store = ProfileStore()
    @State private var healthOK = false
    @State private var hint = ""
    @EnvironmentObject private var history: HistoryStore
    @State private var reminderOn = false
    @AppStorage("remindHour") private var remindHour = 7
    @AppStorage("backupURL") private var backupURL = "http://192.168.5.122:5005/home"
    @AppStorage("backupUser") private var backupUser = ""
    @State private var backup = DataIO.BackupConfig()
    @State private var importer = false
    @State private var importHint = ""


    var body: some View {
        NavigationStack {
            Form {
                Section("个人资料") {
                    HStack {
                        Text("身高")
                        TextField("cm", value: Binding(
                            get: { store.profile.heightCm },
                            set: { store.profile.heightCm = $0 }), format: .number)
                            .multilineTextAlignment(.trailing)
                        Text("cm").foregroundStyle(.secondary)
                    }
                    Stepper("年龄 \(store.profile.age)", value: Binding(
                        get: { store.profile.age },
                        set: { store.profile.age = $0 }), in: 10...90)
                    Toggle("男", isOn: Binding(
                        get: { store.profile.male },
                        set: { store.profile.male = $0 }))
                }

                Section("算法") {
                    Toggle("用阻抗算体脂（商业档）", isOn: Binding(
                        get: { store.profile.useImpedance },
                        set: { store.profile.useImpedance = $0 }))
                    Text(store.profile.useImpedance
                         ? "0.439×(身高²/阻抗) + 0.354×体重 + 0.052×年龄 + 6.47"
                         : "1.2×BMI + 0.23×年龄 − 10.8(男) − 5.4")
                        .font(.caption).foregroundStyle(.secondary)
                }

                Section("体脂对齐") {
                    Stepper("用第 \(store.profile.adcChannel) 路 ADC", value: Binding(
                        get: { store.profile.adcChannel },
                        set: { store.profile.adcChannel = $0 }), in: 1...5)
                    VStack(alignment: .leading) {
                        Text(String(format: "校准偏移 %+.1f 个百分点", store.profile.bodyFatOffset))
                            .font(.subheadline)
                        Slider(value: Binding(
                            get: { store.profile.bodyFatOffset },
                            set: { store.profile.bodyFatOffset = round($0 * 2) / 2 }), in: -10...10, step: 0.5)
                    }
                    Text("默认按 smart-body-scale 2.4.6 的口径（偏移 0）。想跟蚂蚁阿福对齐可再把偏移往上调。")
                        .font(.caption).foregroundStyle(.secondary)
                }

                Section("苹果健康") {
                    Button(healthOK ? "已授权" : "请求健康授权") {
                        Task { healthOK = await HealthStore.shared.requestAuthorization() }
                    }
                    .disabled(!HealthStore.entitled)
                    Button("把当前读数写进去") {
                        Task {
                            guard let w = scale.weightKg else { hint = "还没读数"; return }
                            let p = store.profile
                            let m = BodyMetrics.compute(weightKg: w,
                                                        heightCm: p.heightCm,
                                                        age: p.age,
                                                        male: p.male,
                                                        impedance: scale.impedance,
                                                        algorithm: p.useImpedance ? .commercial : .academic)
                            await HealthStore.shared.save(weightKg: w, bodyFatPercent: m?.bodyFatPercent)
                            hint = "写好了"
                        }
                    }
                    if !hint.isEmpty { Text(hint).foregroundStyle(.secondary) }
                    if !HealthStore.entitled {
                        Text("这个安装包里没有 HealthKit 权限（免费签名被剥掉了），写入苹果健康用不了；其余功能正常。")
                            .font(.caption).foregroundStyle(.orange)
                    }
                }

                Section("提醒") {
                    Toggle("每天提醒", isOn: $reminderOn)
                        .onChange(of: reminderOn) { _, on in
                            Task {
                                if on {
                                    let ok = await Reminder.requestPermission()
                                    if ok { Reminder.schedule(hour: remindHour, minute: 0) }
                                    else { reminderOn = false; hint = "没给通知权限" }
                                } else {
                                    Reminder.cancel()
                                }
                            }
                        }
                    if reminderOn {
                        Stepper("时间 \(remindHour):00", value: $remindHour, in: 5...22)
                            .onChange(of: remindHour) { _, h in Reminder.schedule(hour: h, minute: 0) }
                    }
                }

                Section("导出与备份") {
                    if let url = DataIO.writeTempCSV(from: history.records) {
                        ShareLink(item: url) { Text("导出 CSV（\(history.records.count) 条）") }
                    }
                    Toggle("备份到群晖（WebDAV）", isOn: $backup.enabled)
                    TextField("WebDAV 地址", text: $backupURL)
                        .textInputAutocapitalization(.never)
                    TextField("用户名", text: $backupUser)
                        .textInputAutocapitalization(.never)
                    SecureField("密码", text: $backup.password)
                    Button("立即备份") {
                        Task {
                            var cfg = backup
                            cfg.baseURL = backupURL
                            cfg.user = backupUser
                            let msg = await DataIO.upload(records: history.records, config: cfg)
                            hint = msg
                        }
                    }
                    if !hint.isEmpty { Text(hint).foregroundStyle(.secondary) }
                }

                Section("关于") {
                    HStack {
                        Text("版本")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("健康权限")
                        Spacer()
                        Text(HealthStore.entitled ? "可用" : "不可用")
                            .foregroundStyle(HealthStore.entitled ? .green : .orange)
                    }
                }

                Section("导入备份") {
                    Text("选一个之前导出的 CSV，合并进本地记录（同一个时间点 + 同一体重算同一条，不会重复）。")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("选择 CSV 文件") { importer = true }
                    if !importHint.isEmpty {
                        Text(importHint).font(.caption).foregroundStyle(.green)
                    }
                }
            }
            .navigationTitle("我的")
            .fileImporter(isPresented: $importer,
                          allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
                switch result {
                case .success(let url):
                    guard url.startAccessingSecurityScopedResource() else { return }
                    defer { url.stopAccessingSecurityScopedResource() }
                    if let text = try? String(contentsOf: url, encoding: .utf8) {
                        let parsed = DataIO.parseCSV(text)
                        let added = history.merge(parsed)
                        importHint = "已合并 \(parsed.count) 条，其中新增 \(added) 条"
                    } else {
                        importHint = "读不了这个文件"
                    }
                case .failure:
                    importHint = "取消或选择失败"
                }
            }
        }
    }
}
