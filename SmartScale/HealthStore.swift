import Foundation
import HealthKit

final class HealthStore {
    static let shared = HealthStore()

    /// 三个条件都满足才启用健康功能：
    /// 1) 安装包的描述文件里带 HealthKit entitlement
    /// 2) Info.plist 里有读写权限说明（缺了会被 HealthKit 直接 abort）
    /// 3) 设备支持健康数据
    static let entitled: Bool = {
        guard hasHealthKitEntitlement, hasPurposeStrings else { return false }
        return HKHealthStore.isHealthDataAvailable()
    }()

    private static var hasHealthKitEntitlement: Bool {
        guard let path = Bundle.main.path(forResource: "embedded", ofType: "mobileprovision"),
              let data = FileManager.default.contents(atPath: path) else { return false }
        return String(decoding: data, as: UTF8.self).contains("com.apple.developer.healthkit")
    }

    private static var hasPurposeStrings: Bool {
        let info = Bundle.main.infoDictionary ?? [:]
        let share = info["NSHealthShareUsageDescription"] as? String
        let update = info["NSHealthUpdateUsageDescription"] as? String
        return (share?.isEmpty == false) && (update?.isEmpty == false)
    }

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
        guard Self.entitled else { return false }
        do {
            try await store.requestAuthorization(toShare: writeTypes, read: readTypes)
            return true
        } catch {
            return false
        }
    }

    func save(weightKg: Double, bodyFatPercent: Double?, date: Date = Date()) async {
        guard Self.entitled else { return }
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
