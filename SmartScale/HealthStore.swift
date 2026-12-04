import Foundation
import HealthKit

final class HealthStore {
    static let shared = HealthStore()

    /// 免费签名会把 HealthKit entitlement 剥掉，此时一碰 HKHealthStore 就崩。
    /// 这里读安装包里的描述文件，确认真的有权限才启用健康功能。
    static let entitled: Bool = {
        guard let path = Bundle.main.path(forResource: "embedded", ofType: "mobileprovision"),
              let data = FileManager.default.contents(atPath: path) else {
            return false
        }
        let text = String(decoding: data, as: UTF8.self)
        return text.contains("com.apple.developer.healthkit")
    }()

    private var cachedStore: HKHealthStore?

    private var store: HKHealthStore {
        if let s = cachedStore { return s }
        let s = HKHealthStore()
        cachedStore = s
        return s
    }

    private var readTypes: Set<HKObjectType> {
        var s = Set<HKObjectType>()
        if let m = HKQuantityType.quantityType(forIdentifier: .bodyMass) { s.insert(m) }
        if let f = HKQuantityType.quantityType(forIdentifier: .bodyFatPercentage) { s.insert(f) }
        if let h = HKQuantityType.quantityType(forIdentifier: .height) { s.insert(h) }
        return s
    }

    private var writeTypes: Set<HKSampleType> {
        var s = Set<HKSampleType>()
        if let m = HKQuantityType.quantityType(forIdentifier: .bodyMass) { s.insert(m) }
        if let f = HKQuantityType.quantityType(forIdentifier: .bodyFatPercentage) { s.insert(f) }
        return s
    }

    func requestAuthorization() async -> Bool {
        guard Self.entitled, HKHealthStore.isHealthDataAvailable() else { return false }
        do {
            try await store.requestAuthorization(toShare: writeTypes, read: readTypes)
            return true
        } catch {
            return false
        }
    }

    func save(weightKg: Double, bodyFatPercent: Double?, date: Date = Date()) async {
        guard Self.entitled, HKHealthStore.isHealthDataAvailable() else { return }
        var samples: [HKQuantitySample] = []

        if let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) {
            let q = HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: weightKg)
            samples.append(HKQuantitySample(type: type, quantity: q, start: date, end: date))
        }

        if let fat = bodyFatPercent,
           let type = HKQuantityType.quantityType(forIdentifier: .bodyFatPercentage) {
            let q = HKQuantity(unit: .percent(), doubleValue: fat / 100.0)
            samples.append(HKQuantitySample(type: type, quantity: q, start: date, end: date))
        }

        guard !samples.isEmpty else { return }
        try? await store.save(samples)
    }
}
