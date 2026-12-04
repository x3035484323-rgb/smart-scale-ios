import SwiftUI

struct PhysiqueGuideView: View {
    var body: some View {
        List {
            Section("怎么判") {
                Text("以体脂率和肌肉率两个维度，各自跟自己的标准区间比，分出低 / 平均 / 高，两两组合成 9 种体型。")
                    .font(.subheadline)
                Text("标准区间：体脂率男 10–20%、女 18–28%；肌肉率男 70–86%、女 66–80%。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("判定参考 TANITA 的体型判定思路，属于健康管理提示，不是医学诊断。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("九种体型") {
                ForEach(PhysiqueRating.allTypes, id: \.self) { t in
                    Text(t).font(.subheadline)
                }
            }
        }
        .navigationTitle("体型判定标准")
        .navigationBarTitleDisplayMode(.inline)
    }
}
