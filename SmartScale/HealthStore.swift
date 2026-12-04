import Foundation
import HealthKit

final class HealthStore {
    static let shared = HealthStore()
    private let store = HKHealthStore()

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
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        do {
            try await store.requestAuthorization(toShare: writeTypes, read: readTypes)
            return true
        } catch {
            return false
        }
    }

    func save(weightKg: Double, bodyFatPercent: Double?, date: Date = Date()) async {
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
