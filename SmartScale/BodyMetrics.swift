import Foundation

/// 体成分指标计算（口径见《体脂秤协议》第七节）
struct BodyMetrics {
    let weightKg: Double
    let impedance: Double?
    let bmi: Double
    let bodyFatPercent: Double
    let waterPercent: Double
    let muscleKg: Double
    let proteinPercent: Double
    let boneKg: Double
    let leanKg: Double

    enum Algorithm {
        case academic   // Deurenberg：不用阻抗
        case commercial // 用阻抗算去脂体重
    }

    static func compute(weightKg: Double,
                        heightCm: Double,
                        age: Int,
                        male: Bool,
                        impedance: Double?,
                        algorithm: Algorithm = .commercial,
                        bodyFatOffset: Double = 0) -> BodyMetrics? {
        guard weightKg > 0, heightCm >= 100, heightCm <= 250 else { return nil }

        let hM = heightCm / 100.0
        let bmi = min(max(weightKg / (hM * hM), 1.0), 100.0)

        var fat: Double
        switch algorithm {
        case .academic:
            let base = 1.2 * bmi + 0.23 * Double(age)
            fat = base - (male ? 10.8 : 0) - 5.4
        case .commercial:
            guard let z = impedance, z > 0 else { return nil }
            let h2z = (heightCm * heightCm) / z
            var ffm = male
                ? 0.439 * h2z + 0.354 * weightKg + 0.052 * Double(age) + 6.47
                : 0.412 * h2z + 0.336 * weightKg + 0.048 * Double(age) + 1.75
            ffm = min(max(ffm, 0.35 * weightKg), 0.95 * weightKg)
            fat = (weightKg - ffm) / weightKg * 100.0
        }
        fat = min(max(fat + bodyFatOffset, 5), 55)

        let lean = weightKg * (1 - fat / 100)
        let water = min(max(0.732 * lean / weightKg * 100, 35), 75)
        let bone = min(max(lean * (male ? 0.052 : 0.046), 1.2), 5.5)
        // 肌肉量按「去脂软组织」口径（对齐 Android v2.4.1）
        let muscle = lean
        // 蛋白质约占体重 16–20%，换到瘦体重上约 0.26
        let protein = min(max(lean * 0.26, 0), 100)

        return BodyMetrics(weightKg: weightKg,
                           impedance: impedance,
                           bmi: bmi,
                           bodyFatPercent: fat,
                           waterPercent: water,
                           muscleKg: muscle,
                           proteinPercent: protein,
                           boneKg: bone,
                           leanKg: lean)
    }
}

/// 推荐区间（半成品阶段先按常见的中国成人参考值）
enum MetricsGuide {
    struct Band {
        let title: String
        let normal: ClosedRange<Double>
    }

    static func bmi(_ v: Double) -> Band {
        Band(title: "BMI", normal: 18.5...23.9)
    }

    static func bodyFat(_ v: Double, male: Bool) -> Band {
        Band(title: "体脂率", normal: male ? 10...20 : 18...28)
    }

    static func water(_ v: Double, male: Bool) -> Band {
        Band(title: "体水分", normal: male ? 55...65 : 50...60)
    }

    /// 去脂软组织口径：男 70–86%、女 66–80% 体重
    static func muscle(_ v: Double, weight: Double, male: Bool) -> Band {
        Band(title: "肌肉量",
             normal: male ? (weight * 0.70)...(weight * 0.86)
                          : (weight * 0.66)...(weight * 0.80))
    }

    static func bone(_ v: Double, male: Bool) -> Band {
        Band(title: "骨量", normal: male ? 2.9...3.8 : 2.2...3.0)
    }

    static func protein(_ v: Double) -> Band {
        Band(title: "蛋白质", normal: 16...20)
    }

    static func label(value: Double, band: Band) -> (String, Bool) {
        if value < band.normal.lowerBound { return ("偏低", false) }
        if value > band.normal.upperBound { return ("偏高", false) }
        return ("标准", true)
    }
}
