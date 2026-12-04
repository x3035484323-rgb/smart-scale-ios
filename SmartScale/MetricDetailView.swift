import SwiftUI

/// 指标详情页：解释、推荐区间、当前落点、建议
struct MetricDetailView: View {
    let kind: MetricKind
    let value: Double
    let male: Bool
    let weightKg: Double

    var body: some View {
        List {
            Section {
                HStack(alignment: .firstTextBaseline) {
                    Text(formattedValue)
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(inRange ? .green : .orange)
                    Text(unit).font(.headline).foregroundStyle(.secondary)
                    Spacer()
                    Text(inRange ? "标准" : (value < band.lowerBound ? "偏低" : "偏高"))
                        .font(.subheadline)
                        .foregroundStyle(inRange ? .green : .orange)
                }
            }

            Section("推荐区间") {
                HStack {
                    Text("正常范围")
                    Spacer()
                    Text("\(fmt(band.lowerBound)) – \(fmt(band.upperBound)) \(unit)")
                        .foregroundStyle(.secondary)
                }
                // 落点条
                GeometryReader { geo in
                    let w = geo.size.width
                    let lo = band.lowerBound * 0.6
                    let hi = band.upperBound * 1.4
                    let span = max(hi - lo, 0.001)
                    let pos = min(max((value - lo) / span, 0), 1) * w
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.secondary.opacity(0.15))
                        Capsule()
                            .fill(Color.green.opacity(0.25))
                            .frame(width: w * (band.upperBound - band.lowerBound) / span)
                            .offset(x: w * (band.lowerBound - lo) / span)
                        Circle().fill(inRange ? Color.green : Color.orange)
                            .frame(width: 10, height: 10)
                            .offset(x: pos - 5)
                    }
                }
                .frame(height: 12)
                .padding(.vertical, 6)
            }

            Section("这是什么") {
                Text(kind.explain).font(.subheadline)
            }

            Section("怎么看 / 建议") {
                Text(stateText)
                    .font(.subheadline)
                    .foregroundStyle(inRange ? .green : .orange)
                ForEach(kind.tips(for: value, band: band, male: male), id: \.self) { t in
                    Text("· " + t).font(.subheadline)
                }
            }

            Section {
                Text("参考值按中国成人常见标准，个体差异大，只作趋势参考。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var band: ClosedRange<Double> {
        switch kind {
        case .bmi: return MetricsGuide.bmi(value).normal
        case .bodyFat: return MetricsGuide.bodyFat(value, male: male).normal
        case .water: return MetricsGuide.water(value, male: male).normal
        case .muscle: return MetricsGuide.muscle(value, weight: weightKg, male: male).normal
        case .protein: return MetricsGuide.protein(value).normal
        case .bone: return MetricsGuide.bone(value, male: male).normal
        }
    }

    private var inRange: Bool { band.contains(value) }

    private var stateText: String {
        if value < band.lowerBoundBound { return "低于推荐范围，先补上来" }
        if value > band.upperBoundBound { return "高于推荐范围，需要调整" }
        return "在推荐范围内，保持住"
    }

    private var unit: String {
        switch kind {
        case .bmi: return ""
        case .muscle, .bone: return "kg"
        default: return "%"
        }
    }

    private var formattedValue: String {
        switch kind {
        case .bmi: return String(format: "%.1f", value)
        case .muscle, .bone: return String(format: "%.1f", value)
        default: return String(format: "%.1f", value)
        }
    }

    private func fmt(_ v: Double) -> String {
        kind == .bmi ? String(format: "%.1f", v) : String(format: "%.0f", v)
    }
}

enum MetricKind: String, CaseIterable, Identifiable {
    case bmi, bodyFat, water, muscle, protein, bone

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bmi: return "BMI"
        case .bodyFat: return "体脂率"
        case .water: return "体水分"
        case .muscle: return "肌肉量"
        case .protein: return "蛋白质"
        case .bone: return "骨量"
        }
    }

    var explain: String {
        switch self {
        case .bmi:
            return "体重除以身高的平方，衡量体重与身高是否相称。它不区分肌肉和脂肪，练得壮的人容易被判「超重」。"
        case .bodyFat:
            return "脂肪占体重的比例。秤用微弱电流测电阻抗推算，喝水、运动、脚底干湿都会影响结果，同一天内波动 1–3 个百分点很正常。"
        case .water:
            return "身体总水分占体重的比例，肌肉里水多、脂肪里水少，所以它跟体脂率是反着走的。"
        case .muscle:
            return "这里的肌肉量按「去脂软组织」口径估算，等于去脂体重，包含骨骼肌、平滑肌、心肌以及肌肉里的水分和结缔组织，不等于骨骼肌率，别和健身房的骨骼肌数值混着比。"
        case .protein:
            return "体内蛋白质占体重的比例，反映营养与肌肉储备，长期偏低多半是吃得不够或掉肌肉。"
        case .bone:
            return "骨量估算值，跟体重和年龄相关。它不是骨密度检查，只能看趋势。"
        }
    }

    /// 按当前落点给不同建议（偏高 / 标准 / 偏低）
    func tips(for value: Double, band: ClosedRange<Double>, male: Bool) -> [String] {
        if value < band.lowerBoundBound { return lowTips }
        if value > band.upperBoundBound { return highTips }
        return normalTips
    }

    private var normalTips: [String] {
        switch self {
        case .bmi:
            return ["保持现在的吃动平衡，每周固定时间称一次",
                    "BMI 正常也要看腰围，男性 90cm、女性 85cm 是警戒线",
                    "体重稳定时别频繁改动饮食结构"]
        case .bodyFat:
            return ["保持力量训练，守住现在的肌肉量",
                    "体脂不必追更低，过低反而影响激素和免疫力",
                    "同一时间空腹测，数据才可比"]
        case .water:
            return ["维持每天 1500–2000ml 饮水，别等渴了再喝",
                    "运动后补一点含钠的饮品，水分更稳"]
        case .muscle:
            return ["保持每周 2–3 次抗阻训练",
                    "蛋白质按每公斤体重 1.2–1.6g 安排"]
        case .protein:
            return ["每餐都放一份优质蛋白，吸收更平稳",
                    "训练日可适当加量"]
        case .bone:
            return ["负重运动（快走、爬楼）有助维持骨量",
                    "钙与维生素 D 按日常推荐量补足即可"]
        }
    }

    private var highTips: [String] {
        switch self {
        case .bmi:
            return ["先降总量：主食减一成、晚餐少一点精致碳水",
                    "每周 150 分钟中等强度有氧，先稳住再提速",
                    "每月掉 1–2kg 是安全速度，掉太快会带掉肌肉"]
        case .bodyFat:
            return ["热量缺口控制在每天 300–500 千卡",
                    "保住蛋白质摄入，配合力量训练防掉肌肉",
                    "别做极端节食，反弹概率高"]
        case .water:
            return ["偏高多为运动后或水肿，静息再测一次",
                    "夜里脚踝肿、白天乏力要留意心肾功能，必要时就医"]
        case .muscle:
            return ["肌肉量偏高本身不是问题，配合体脂一起看",
                    "注意柔韧性与关节负荷，训练别只堆重量"]
        case .protein:
            return ["偏高多见于高蛋白饮食，注意多喝水",
                    "肾功能异常者要按医嘱控制蛋白摄入"]
        case .bone:
            return ["骨量数值偏高通常无碍，多为体重较大所致",
                    "继续保持负重运动"]
        }
    }

    private var lowTips: [String] {
        switch self {
        case .bmi:
            return ["先补足总热量，三餐定时，加一到两次加餐",
                    "优先增加主食和优质脂肪，别只靠零食堆热量",
                    "半年内体重持续下降且找不到原因，要查一下甲功和消化系统"]
        case .bodyFat:
            return ["体脂过低会影响激素与免疫，女性尤其明显",
                    "提高优质脂肪比例：坚果、深海鱼、橄榄油",
                    "配合力量训练，让体重涨在肌肉上"]
        case .water:
            return ["先看喝水量，每天至少 1500ml",
                    "出汗多时补水要带电解质",
                    "长期偏低伴随头晕乏力，建议就医查一下"]
        case .muscle:
            return ["增加抗阻训练频率，每周至少两次大肌群",
                    "蛋白质分散到每餐，每公斤体重 1.2–1.6g",
                    "减脂期掉肌肉快，要放缓节奏"]
        case .protein:
            return ["每餐加一份蛋、奶、鱼或豆制品",
                    "总热量不足时先补够热量，蛋白才能被利用"]
        case .bone:
            return ["补足钙与维生素 D，多晒太阳",
                    "做负重运动，别只做游泳和骑行",
                    "数值长期偏低建议做一次骨密度检查"]
        }
    }

    var legacyTips: [String] {
        switch self {
        case .bmi:
            return ["每周固定时间称一次，比单次数值更有意义",
                    "BMI 正常但腰围偏大，仍要留意内脏脂肪",
                    "落差 2 以上先看趋势，别为一次波动焦虑"]
        case .bodyFat:
            return ["同一时间、空腹、赤脚测，数据才可比",
                    "先看 2–4 周的趋势，不看单次",
                    "体脂降得过快往往同时掉肌肉，减重速度控制在每周 0.5–1% 体重"]
        case .water:
            return ["早上起床后偏低，运动后偏高",
                    "长期偏低先看喝水量和盐分",
                    "别为了「水分好看」猛灌水，隔天就回落"]
        case .muscle:
            return ["配合力量训练，蛋白质每天 1.2–1.6 g/kg",
                    "减脂期肌肉掉得比脂肪快，要盯住这个数",
                    "短期内上下 0.5 kg 属于测量误差"]
        case .protein:
            return ["长期偏低要加优质蛋白：蛋、奶、鱼、豆",
                    "肾病患者按医嘱，不要自己加量",
                    "和肌肉量一起看，同向下降才说明问题"]
        case .bone:
            return ["骨量随年龄缓慢下降属正常",
                    "负重运动 + 足量钙和维 D 有帮助",
                    "真要查骨密度得去医院做 DXA，秤测不出来"]
        }
    }
}
