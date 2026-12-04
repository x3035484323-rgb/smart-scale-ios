import SwiftUI

/// 成员管理与切换
struct MemberView: View {
    @ObservedObject var store: MemberStore
    @State private var editing: Member?
    @State private var newName = ""

    var body: some View {
        List {
            Section("当前归属") {
                Picker("归属成员", selection: $store.activeID) {
                    Text("全员智能匹配").tag(UUID?.none)
                    ForEach(store.members) { m in
                        Text(m.name).tag(UUID?.some(m.id))
                    }
                }
            }

            Section("成员") {
                ForEach(store.members) { m in
                    Button {
                        editing = m
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.name)
                                Text(String(format: "%.0fcm · %d岁 · %@",
                                            m.heightCm, m.age, m.male ? "男" : "女"))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if m.isOwner {
                                Text("本人")
                                    .font(.caption2)
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Color.accentColor.opacity(0.15), in: Capsule())
                            }
                            if let w = m.lastWeightKg {
                                Text(String(format: "%.1f kg", w))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        if !m.isOwner {
                            Button("设为本人") { store.setOwner(m.id) }
                                .tint(.blue)
                        }
                    }
                }
                .onDelete { idx in
                    idx.map { store.members[$0].id }.forEach(store.remove)
                }
            }

            Section("新增）") {
                HStack {
                    TextField("名字", text: $newName)
                    Button("添加") {
                        let name = newName.trimmingCharacters(in: .whitespaces)
                        guard !name.isEmpty else { return }
                        store.add(Member(name: name, heightCm: 170, age: 30, male: false, lastWeightKg: nil))
                        newName = ""
                    }
                }
            }
        }
        .navigationTitle("成员")
        .sheet(item: $editing) { m in
            MemberEditor(member: m) { updated in
                if let i = store.members.firstIndex(where: { $0.id == updated.id }) {
                    store.members[i] = updated
                }
            }
        }
    }
}

struct MemberEditor: View {
    @State var member: Member
    let onSave: (Member) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("名字", text: $member.name)
                HStack {
                    Text("身高")
                    TextField("cm", value: $member.heightCm, format: .number)
                        .multilineTextAlignment(.trailing)
                }
                Stepper("年龄 \(member.age)", value: $member.age, in: 1...99)
                Toggle("男", isOn: $member.male)
            }
            .navigationTitle(member.name)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { onSave(member); dismiss() }
                }
            }
        }
    }
}
