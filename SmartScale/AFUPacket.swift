import Foundation

/// AFU 秤 0xAC 包解析
/// 依据实测逆向（WeighTrace / smart-body-scale v2.3.6）修正：
/// - 帧用 raw[18] 的 opcode 区分：D5 体重、D6 ADC/阻抗、D8 历史、DF 设置
/// - 体重 = ((raw[3]-0x68)<<16 | raw[4]<<8 | raw[5]) / 1000  kg
/// - 稳定 = raw[6] == 0x02 且体重 > 0
/// - 阻抗只来自 D6：count = raw[2]，从 index 4 起每路 2 字节大端
struct AFUPacket {
    enum Kind { case weight, impedance, history, settings }

    let type: Kind
    let raw: Data

    init?(data: Data) {
        guard let first = data.first else { return nil }

        if data.count >= 20, first == 0xAC {
            switch data[18] {
            case 0xD5: type = .weight
            case 0xD6: type = .impedance
            case 0xD8: type = .history
            case 0xDF: type = .settings
            default: return nil
            }
        } else {
            switch first {
            case 0xD5: type = .weight
            case 0xD6: type = .impedance
            case 0xD8: type = .history
            case 0xDF: type = .settings
            default: return nil
            }
        }
        raw = data
    }

    /// 20 字节用户参数帧：AC 27 + 时间戳 + 时区 + 身高 + 年龄 + 性别 + 校验
    static func profileCommand(heightCm: Int,
                               age: Int,
                               male: Bool,
                               date: Date = .now,
                               timeZone: TimeZone = .current) -> Data {
        let ts = UInt32(clamping: Int64(date.timeIntervalSince1970))
        let quarters = timeZone.secondsFromGMT(for: date) / 900

        var b: [UInt8] = [
            0xAC, 0x27,
            UInt8((ts >> 24) & 255), UInt8((ts >> 16) & 255),
            UInt8((ts >> 8) & 255), UInt8(ts & 255),
            UInt8(truncatingIfNeeded: quarters), 0, 1,
            UInt8(clamping: heightCm), 0, 0,
            UInt8(clamping: age), male ? 1 : 2,
            0, 0, 0x03, 0, 0xD0,
        ]
        let sum = b[2..<19].reduce(0) { $0 + Int($1) }
        b.append(UInt8(truncatingIfNeeded: sum))
        return Data(b)
    }

    private var payload32: UInt32 {
        guard raw.count >= 5 else { return 0 }
        return UInt32(raw[1]) | UInt32(raw[2]) << 8 | UInt32(raw[3]) << 16 | UInt32(raw[4]) << 24
    }

    var stable: Bool {
        if raw.first == 0xAC {
            return raw.count >= 7 && raw[6] == 0x02 && weight > 0
        }
        return payload32 & 0x8000_0000 != 0
    }

    var weight: Double {
        if raw.first == 0xAC {
            guard raw.count >= 6, raw[3] >= 0x68 else { return 0 }
            let base = UInt32(raw[3] - 0x68)
            let rawVal = (base << 16) | (UInt32(raw[4]) << 8) | UInt32(raw[5])
            return Double(rawVal) / 1000.0
        }
        return Double(payload32 & 0x0003_FFFF) / 1000.0
    }

    /// D6 帧里的多路 ADC（原始值）
    var adcs: [Double] {
        if raw.first == 0xAC {
            guard raw.count >= 19, raw[18] == 0xD6 else { return [] }
            let count = Int(raw[2])
            let start = 4
            guard count > 0, start + count * 2 <= raw.count else { return [] }
            return (0..<count).map { i in
                let o = start + i * 2
                return Double(UInt16(raw[o]) << 8 | UInt16(raw[o + 1]))
            }
        }
        guard raw.first == 0xD6, raw.count >= 3 else { return [] }
        return [Double(UInt16(raw[1]) << 8 | UInt16(raw[2]))]
    }

    /// D6 帧里附带的体重（低 18 位）
    var adcWeight: Double {
        guard raw.first == 0xAC, raw.count >= 20, raw[18] == 0xD6 else { return 0 }
        let v = UInt32(raw[9]) << 24 | UInt32(raw[10]) << 16 | UInt32(raw[11]) << 8 | UInt32(raw[12])
        return Double(v & 0x0003_FFFF) / 1000.0
    }

    /// ADC 归一化成欧姆：超过 1500 的那路是压缩编码，按实测公式还原
    static func normalizeImpedances(_ adcs: [Double], weight: Double) -> [Double] {
        if adcs.count == 5 {
            return [adcs[4], adcs[0], adcs[1], adcs[2], adcs[3]].map(round2)
        }
        return adcs.map { adc in
            let v: Double
            if adc >= 1500, weight > 0 {
                v = (((adc - 1000) + ((weight * 10) * -0.4)) / 0.6) / 10
            } else {
                v = adc
            }
            return round2(v)
        }
    }

    private static func round2(_ v: Double) -> Double { (v * 100).rounded() / 100 }
}
