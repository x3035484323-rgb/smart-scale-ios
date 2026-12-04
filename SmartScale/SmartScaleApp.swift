import SwiftUI

@main
struct SmartScaleApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
    }
}

struct RootView: View {
    @StateObject private var scale = ScaleManager()
    @StateObject private var history = HistoryStore()

    var body: some View {
        TabView {
            MeasureView(scale: scale, history: history)
                .tabItem { Label("测量", systemImage: "scalemass") }
            HistoryView(scale: scale, history: history)
                .tabItem { Label("趋势", systemImage: "chart.line.uptrend.xyaxis") }
            ProfileView(scale: scale)
                .tabItem { Label("我的", systemImage: "person") }
        }
        .environmentObject(history)
    }
}

// MARK: - 个人资料

struct Profile: Codable {
    var heightCm: Double = 175
    var age: Int = 28
    var male: Bool = true
    var useImpedance: Bool = true
    /// D6 帧有多个 ADC 时用第几路（1 起）
    var adcChannel: Int = 1
    /// 跟官方 App 对齐用的偏移，单位百分点
    var bodyFatOffset: Double = 0   // 默认 0 = 与 smart-body-scale 2.4.6 一致
}

@MainActor
final class ProfileStore: ObservableObject {
    @Published var profile: Profile {
        didSet { save() }
    }
    private let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("profile.json")

    init() {
        if let d = try? Data(contentsOf: url),
           let p = try? JSONDecoder().decode(Profile.self, from: d) {
            profile = p
        } else {
            profile = Profile()
        }
    }

    private func save() {
        if let d = try? JSONEncoder().encode(profile) {
            try? d.write(to: url, options: .atomic)
        }
    }
}
