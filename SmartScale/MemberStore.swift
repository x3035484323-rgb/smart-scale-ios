import Foundation

struct Member: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var heightCm: Double
    var age: Int
    var male: Bool
    /// 最近一次体重，用于「就近匹配」
    var lastWeightKg: Double?
    /// 这台手机的主人：只有他的数据写入苹果健康
    var isOwner: Bool = false
}

@MainActor
final class MemberStore: ObservableObject {
    @Published var members: [Member] = [] {
        didSet { save() }
    }
    /// nil 表示「全员智能匹配」
    @Published var activeID: UUID? = nil

    private let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("members.json")

    init() { load() }

    var active: Member? {
        members.first { $0.id == activeID }
    }

    /// 按体重找最接近的成员；差值超过阈值时返回 nil，让上层确认
    func match(weightKg: Double, threshold: Double = 5) -> (member: Member?, gap: Double) {
        guard let nearest = members.min(by: {
            abs(($0.lastWeightKg ?? .infinity) - weightKg) < abs(($1.lastWeightKg ?? .infinity) - weightKg)
        }), let last = nearest.lastWeightKg else {
            // 都还没有历史体重，交给上层询问
            return (nil, .infinity)
        }
        let gap = abs(last - weightKg)
        return (gap <= threshold ? nearest : nil, gap)
    }

    func updateWeight(_ kg: Double, for id: UUID) {
        guard let i = members.firstIndex(where: { $0.id == id }) else { return }
        members[i].lastWeightKg = kg
    }

    func add(_ m: Member) {
        var copy = m
        if members.isEmpty { copy.isOwner = true }
        members.append(copy)
    }

    /// 把某个成员设为本人（互斥）
    func setOwner(_ id: UUID) {
        for i in members.indices {
            members[i].isOwner = (members[i].id == id)
        }
    }

    var owner: Member? { members.first { $0.isOwner } }

    func remove(_ id: UUID) {
        members.removeAll { $0.id == id }
        if activeID == id { activeID = nil }
    }

    private func load() {
        if let d = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([Member].self, from: d) {
            members = list
        }
        if members.isEmpty {
            members = [Member(name: "我", heightCm: 175, age: 28, male: true, lastWeightKg: nil, isOwner: true)]
        }
    }

    private func save() {
        if let d = try? JSONEncoder().encode(members) {
            try? d.write(to: url, options: .atomic)
        }
    }
}
