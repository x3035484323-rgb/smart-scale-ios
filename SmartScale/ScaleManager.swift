import Foundation
import CoreBluetooth

@MainActor
final class ScaleManager: NSObject, ObservableObject {
    enum Phase: Equatable {
        case idle
        case scanning
        case connecting
        case connected      // 等上秤
        case measuring      // 读数在变
        case stable         // 稳定，待锁定
        case locked         // 已锁定

        var text: String {
            switch self {
            case .idle: return "未开始"
            case .scanning: return "扫描中…"
            case .connecting: return "连接中…"
            case .connected: return "已连接，请赤脚上秤"
            case .measuring: return "正在测量，请保持站立"
            case .stable: return "读数稳定中…"
            case .locked: return "测量完成 · 数据已锁定"
            }
        }
    }

    @Published var phase: Phase = .idle
    @Published var weightKg: Double?
    @Published var impedance: Double?
    @Published var devices: [CBPeripheral] = []
    @Published var deviceNames: [UUID: String] = [:]
    /// 调试用：不过滤，全部列出来（delegate 在非隔离上下文里读，故不加 @Published）
    nonisolated(unsafe) var showAll = false
    /// 由界面注入：用第几路 ADC
    var profileChannel = 1

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var writeChar: CBCharacteristic?

    // 稳定判定：连续 N 帧读数一致才算锁定
    private var lastWeight: Double = 0
    private var sameCount = 0
    private let stableFrames = 2

    // 连接巡检 / 无数据超时（对齐 Android v2.3.6 的做法）
    private var watchTimer: Timer?
    private var lastPacketAt = Date()
    private var lastScanAt = Date.distantPast
    /// 系统对重复 startScan 有频控，1.2 秒内不重复启动
    private let scanCooldown: TimeInterval = 1.2
    private var measureStartedAt: Date?
    private let noDataTimeout: TimeInterval = 10

    nonisolated static let nameKeywords = ["AFU", "WL-TZ", "TZ-A1"]
    nonisolated static let serviceUUID = CBUUID(string: "FFB0")
    nonisolated static let notifyUUID = CBUUID(string: "FFB2")

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func start() {
        guard central.state == .poweredOn else {
            phase = .idle
            return
        }
        devices = []
        phase = .scanning
        beginScan()
        startWatchdog()
    }

    private func beginScan() {
        guard Date().timeIntervalSince(lastScanAt) >= scanCooldown else { return }
        lastScanAt = Date()
        central.scanForPeripherals(withServices: nil, options: nil)
    }

    func stop() {
        central.stopScan()
        if phase == .scanning { phase = .idle }
    }

    func connect(_ device: CBPeripheral) {
        central.stopScan()
        peripheral = device
        device.delegate = self
        phase = .connecting
        central.connect(device, options: nil)
    }

    func reset() {
        weightKg = nil
        impedance = nil
        lastWeight = 0
        sameCount = 0
        measureStartedAt = nil
        lastPacketAt = Date()
        if peripheral != nil { phase = .connected } else { phase = .idle }
    }

    private func startWatchdog() {
        watchTimer?.invalidate()
        watchTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func stopWatchdog() {
        watchTimer?.invalidate()
        watchTimer = nil
    }

    private func tick() {
        // 空闲且没在扫：重新拉起扫描
        if peripheral == nil, phase == .idle || phase == .scanning {
            if central.state == .poweredOn {
                beginScan()
                phase = .scanning
            }
            return
        }
        // 测量中超过 10 秒没有新包：按「仅体重」兜底，允许下秤结束
        if let started = measureStartedAt,
           Date().timeIntervalSince(lastPacketAt) > noDataTimeout,
           let w = weightKg, w > 0, phase != .locked {
            phase = .locked
            _ = started
        }
    }

    private func handshake(heightCm: Int, age: Int, male: Bool) {
        guard let ch = writeChar, let p = peripheral else { return }
        let cmd = AFUPacket.profileCommand(heightCm: heightCm, age: age, male: male)
        p.writeValue(cmd, for: ch, type: .withResponse)
    }

    fileprivate func handle(_ data: Data) {
        guard phase != .locked else { return }   // 锁定后不再变
        guard let pkt = AFUPacket(data: data) else { return }
        lastPacketAt = Date()

        switch pkt.type {
        case .weight:
            let w = pkt.weight
            guard w > 0 else { return }
            if measureStartedAt == nil { measureStartedAt = Date() }
            weightKg = w

            if pkt.stable && abs(w - lastWeight) < 0.02 {
                sameCount += 1
            } else {
                sameCount = 0
            }
            lastWeight = w

            if sameCount >= stableFrames {
                phase = .locked     // 体重锁定；若有 D6 帧再补阻抗
            } else if pkt.stable {
                phase = .stable
            } else {
                phase = .measuring
            }

        case .impedance:
            let adcs = AFUPacket.normalizeImpedances(pkt.adcs, weight: pkt.adcWeight > 0 ? pkt.adcWeight : (weightKg ?? 0))
            let channel = max(1, min(profileChannel, adcs.count))
            let picked = adcs.count >= channel ? adcs[channel - 1] : adcs.first
            if let z = picked, z >= 100, z <= 1500 {
                impedance = z
                if weightKg != nil { phase = .locked }
            }

        default:
            break
        }
    }
}

extension ScaleManager: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        Task { @MainActor in
            if central.state == .poweredOn, self.phase == .scanning { self.start() }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didDiscover peripheral: CBPeripheral,
                                    advertisementData: [String: Any],
                                    rssi RSSI: NSNumber) {
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? ""
        let upper = name.uppercased()

        var hit = ScaleManager.nameKeywords.contains { upper.contains($0) }

        // 很多 AFU 秤没有名字，只带 FFB0 服务或 27AC 服务数据
        if !hit, let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID],
           services.contains(ScaleManager.serviceUUID) {
            hit = true
        }
        if !hit, let data = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data],
           data.keys.contains(CBUUID(string: "27AC")) {
            hit = true
        }
        if showAll { hit = true }
        guard hit else { return }
        Task { @MainActor in
            if !self.devices.contains(where: { $0.identifier == peripheral.identifier }) {
                self.devices.append(peripheral)
            }
            self.deviceNames[peripheral.identifier] = name.isEmpty ? "(无名字)" : name
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        Task { @MainActor in
            self.phase = .connected
            peripheral.discoverServices([ScaleManager.serviceUUID])
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didDisconnectPeripheral peripheral: CBPeripheral,
                                    error: Error?) {
        Task { @MainActor in
            if self.phase != .locked { self.phase = .idle }
        }
    }
}

extension ScaleManager: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for s in peripheral.services ?? [] {
            peripheral.discoverCharacteristics(nil, for: s)
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didDiscoverCharacteristicsFor service: CBService,
                                error: Error?) {
        for ch in service.characteristics ?? [] {
            if ch.properties.contains(.notify) || ch.properties.contains(.indicate) {
                peripheral.setNotifyValue(true, for: ch)
            }
            if ch.properties.contains(.write) || ch.properties.contains(.writeWithoutResponse) {
                Task { @MainActor in
                    self.writeChar = ch
                    self.handshake(heightCm: 175, age: 28, male: true)
                }
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didUpdateValueFor characteristic: CBCharacteristic,
                                error: Error?) {
        guard let data = characteristic.value else { return }
        Task { @MainActor in self.handle(data) }
    }
}
