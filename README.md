# 体脂秤 iOS 版（SwiftUI）

照着 `AFU体脂秤协议.md` 写的原生 iOS 版本，能扫秤、读重量/阻抗、写进苹果健康。

## 怎么用

1. 找一台 **Mac**，装 Xcode 15 以上。
2. Xcode → File → New → Project → iOS App，名字叫 `SmartScale`，Interface 选 SwiftUI。
3. 把本目录 `SmartScale/` 下的四个 `.swift` 文件拖进工程（勾选 Copy items if needed）。
4. 打开 `Info.plist`（或在 Target → Info 里加），补两条：

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>连接体脂秤需要蓝牙</string>
<key>NSHealthShareUsageDescription</key>
<string>读取身高体重用于计算体脂</string>
<key>NSHealthUpdateUsageDescription</key>
<string>把称重结果写入苹果健康</string>
```

5. Target → Signing & Capabilities → 加 **HealthKit**。
6. 真机运行（模拟器没有蓝牙）。

## 现在能做到什么

- 扫广播名带 `AFU / WL-TZ / TZ-A1` 的秤
- 连上后自动订阅通知，发 `0xFD` 握手
- 解析 `0xAC` 帧：体重 `((b3-0x68)<<16 | b4<<8 | b5) / 1024` kg
- 阻抗 `(b7<<8 | b8)`，有效区间 100–1500
- 稳定后写 HealthKit 的体重、体脂

## 还没做

- 体脂率现在用 Deurenberg 公式兜底，Android 里那套原公式还没扒（在 `ScaleRepository.recalculate`）
- 0xFFB0 下面哪个特征可写、哪个可通知，要对真机看 GATT 表再定
- 0xFD 之后的完整握手序列（可能还有 3–4 帧）

先把上面三条补上，就能跟原 App 一样用了。
