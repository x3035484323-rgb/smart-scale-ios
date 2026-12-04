import Foundation

/// 综合数据分析（全部本地计算，不联网）
struct BodyAnalysis {
    struct Item {
        let title: String
        let value: Double
        let state: String
        let range: String
        let advice: String
    }

    let items: [Item]
    let focus: [String]
    let exercise: [String]
    let diet: [String]

    static func make(from m: BodyMetrics, heightCm: Double, male: Bool) -> BodyAnalysis {
        var items: [Item] = []
        var focus: [String] = []

        func push(_ kind: MetricKind, _ value: Double, _ band: ClosedRange<Double>, _ unit: String) {
            let state: String
            if value < band.lowerBound { state = "偏低" }
            else if value > band.upperBound { state = "偏高" }
            else { state = "标准" }
            let rangeText = String(format: "%.1f–%.1f%@", band.lowerBound, band.upperBound, unit)
            items.append(Item(title: kind.title,
                              value: value,
                              state: state,
                              range: rangeText,
                              advice: state))
            if state != "标准" { focus.append("\(kind.title)\(state)") }
        }

        push(.bmi, m.bmi, 18.5...23.9, "")
        push(.bodyFat, m.bodyFatPercent, male ? 10...20 : 18...28, "%")
        push(.water, m.waterPercent, male ? 55...65 : 50...60, "%")
        push(.muscle, m.muscleKg, MetricsGuide.muscle(m.muscleKg, weight: m.weightKg, male: male).normal, "kg")
        push(.protein, m.proteinPercent, 16...20, "%")
        push(.bone, m.boneKg, male ? 2.9...3.8 : 2.2...3.0, "kg")

        var exercise: [String] = []
        var diet: [String] = []

        if m.bmi > 23.9 || m.bodyFatPercent > (male ? 20 : 28) {
            exercise = ["每周 150 分钟中等强度有氧（快走、慢跑、骑车）",
                        "每周 2 次全身抗阻，保住肌肉",
                        "久坐每小时起身活动 3 分钟"]
            diet = ["热量缺口每天 300–500 千卡，别断食",
                    "每餐一掌心蛋白质，主食换一半粗粮",
                    "少喝含糖饮料，水果每天 200–350g"]
        } else if m.bmi < 18.5 || m.bodyFatPercent < (male ? 10 : 18) {
            exercise = ["以力量训练为主，每周 3 次大肌群",
                        "有氧别过量，控制在每周 3 次以内"]
            diet = ["总热量每天加 300 千卡，三餐定时",
                    "优质脂肪：坚果、深海鱼、橄榄油",
                    "训练后 1 小时内补蛋白 + 碳水"]
        } else {
            exercise = ["保持每周 2–3 次抗阻 + 2 次有氧",
                        "关注体脂和肌肉的比值，而不是体重数字"]
            diet = ["蛋白质每天每公斤体重 1.2–1.6g",
                    "蔬菜每天 300–500g，饮水 1500–2000ml"]
        }

        if m.waterPercent < (male ? 55 : 50) {
            diet.append("先补够水：每天 1500ml 起步，出汗多要补电解质")
        }
        if m.boneKg < (male ? 2.9 : 2.2) {
            exercise.append("增加负重活动（快走、爬楼），有助维持骨量")
            diet.append("补足钙与维生素 D，多晒太阳")
        }

        return BodyAnalysis(items: items, focus: focus, exercise: exercise, diet: diet)
    }
}
