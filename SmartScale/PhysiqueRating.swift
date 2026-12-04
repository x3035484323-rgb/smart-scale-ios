import Foundation

/// TANITA 式九型体型判定：以「体脂率」和「肌肉率」各自相对标准的高低组合
enum PhysiqueRating {
    enum Level: String {
        case low = "低", mid = "平均", high = "高"
    }

    struct Result {
        let fat: Level
        let muscle: Level
        let name: String
        let note: String
    }

    static func musclePercent(_ m: BodyMetrics) -> Double {
        m.weightKg > 0 ? m.muscleKg / m.weightKg * 100 : 0
    }

    static func level(_ v: Double, band: ClosedRange<Double>) -> Level {
        if v < band.lowerBound { return .low }
        if v > band.upperBound { return .high }
        return .mid
    }

    static func evaluate(_ m: BodyMetrics, male: Bool) -> Result {
        let fatBand: ClosedRange<Double> = male ? 10...20 : 18...28
        let muscleBand: ClosedRange<Double> = male ? 70...86 : 66...80

        let fat = level(m.bodyFatPercent, band: fatBand)
        let muscle = level(musclePercent(m), band: muscleBand)

        let name: String
        let note: String
        switch (fat, muscle) {
        case (.low, .low):
            name = "瘦弱型"
            note = "体重偏轻、肌肉也少，优先补总热量和力量训练。"
        case (.low, .mid), (.mid, .mid):
            name = "标准型"
            note = "体脂与肌肉都在平均范围，保持现在的吃动平衡即可。"
        case (.low, .high):
            name = "肌肉型"
            note = "体脂低、肌肉足，注意柔韧性与关节恢复。"
        case (.mid, .low):
            name = "运动不足型"
            note = "体脂处于平均，但肌肉偏少，多因久坐少动，加抗阻训练。"
        case (.mid, .high):
            name = "标准肌肉型"
            note = "体脂平均、肌肉充足，属于较为理想的构成。"
        case (.high, .low):
            name = "瘦胖子（小型肥胖）"
            note = "外观不胖，但体脂偏高、肌肉少，先增肌再谈减重。"
        case (.high, .mid):
            name = "肥胖型（中型肥胖）"
            note = "脂肪明显超标，热量缺口 + 有氧为主，同时保住肌肉。"
        case (.high, .high):
            name = "体格结实型（大型肥胖）"
            note = "体脂与肌肉双高，体格结实，重点是降体脂而非掉体重。"
        }
        return Result(fat: fat, muscle: muscle, name: name, note: note)
    }

    static let allTypes = [
        "瘦弱型：体脂低、肌肉少，先补热量与力量训练。",
        "标准型：体脂与肌肉都在平均范围。",
        "肌肉型：体脂低、肌肉足，注意恢复。",
        "运动不足型：体脂平均但肌肉偏少，久坐少动。",
        "标准肌肉型：体脂平均、肌肉充足。",
        "瘦胖子（小型肥胖）：外观不胖，体脂偏高、肌肉少。",
        "肥胖型（中型肥胖）：脂肪明显超标，肌肉一般。",
        "体格结实型（大型肥胖）：体脂与肌肉双高。",
    ]
}
