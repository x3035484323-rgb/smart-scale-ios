import Foundation

/// CSV 导出 + 备份到群晖（WebDAV）
enum DataIO {
    // MARK: - CSV

    static func csv(from records: [MeasurementRecord]) -> String {
        var lines = ["时间,体重kg,阻抗Ω,体脂率%,BMI"]
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"

        for r in records {
            let cells = [
                df.string(from: r.at),
                String(format: "%.2f", r.weightKg),
                r.impedance.map { String(format: "%.0f", $0) } ?? "",
                r.bodyFatPercent.map { String(format: "%.1f", $0) } ?? "",
                r.bmi.map { String(format: "%.1f", $0) } ?? "",
            ]
            lines.append(cells.joined(separator: ","))
        }
        return lines.joined(separator: "\n")
    }

    static func writeTempCSV(from records: [MeasurementRecord]) -> URL? {
        let name = "weight-\(Int(Date().timeIntervalSince1970)).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let text = csv(from: records)
        do {
            try text.data(using: .utf8)?.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// 解析我们导出的 CSV，供合并导入
    static func parseCSV(_ text: String) -> [MeasurementRecord] {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        var out: [MeasurementRecord] = []
        for line in text.split(separator: "\n").dropFirst() {
            let cells = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            guard cells.count >= 2, let at = df.date(from: cells[0]), let w = Double(cells[1]) else { continue }
            out.append(MeasurementRecord(at: at,
                                         weightKg: w,
                                         impedance: cells.count > 2 ? Double(cells[2]) : nil,
                                         bodyFatPercent: cells.count > 3 ? Double(cells[3]) : nil,
                                         bmi: cells.count > 4 ? Double(cells[4]) : nil))
        }
        return out
    }

    // MARK: - WebDAV 备份（群晖）

    struct BackupConfig: Codable {
        var enabled = false
        var baseURL = "http://192.168.5.122:5005/home"   // 群晖 WebDAV 默认 5005/5006
        var user = ""
        var password = ""
        var filename = "weight.csv"
    }

    static func upload(records: [MeasurementRecord], config: BackupConfig) async -> String {
        guard config.enabled, !config.baseURL.isEmpty else { return "没开备份" }
        guard let url = URL(string: config.baseURL.hasSuffix("/") ? config.baseURL + config.filename
                                                            : config.baseURL + "/" + config.filename) else {
            return "地址不对"
        }

        var req = URLRequest(url: url)
        req.httpMethod = "PUT"
        req.setValue("text/csv; charset=utf-8", forHTTPHeaderField: "Content-Type")
        if !config.user.isEmpty {
            let raw = "\(config.user):\(config.password)"
            if let data = raw.data(using: .utf8) {
                req.setValue("Basic " + data.base64EncodedString(), forHTTPHeaderField: "Authorization")
            }
        }
        req.httpBody = csv(from: records).data(using: .utf8)

        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            return (200...299).contains(code) ? "备份成功（\(code)）" : "备份失败（HTTP \(code)）"
        } catch {
            return "备份失败：\(error.localizedDescription)"
        }
    }
}
