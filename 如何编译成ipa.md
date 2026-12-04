# 用 GitHub Actions 把它编译成 ipa

电脑上没有 Mac 也能出 ipa：让 GitHub 的 macOS 机器替你编译。

## 一、传到 GitHub

1. 装好 Git（Windows 上装 Git for Windows 就行）。
2. 在 GitHub 新建一个**私有**仓库，比如 `smart-scale-ios`，什么都不要初始化。
3. 在这个 `ios-scale` 目录里执行（把地址换成你自己的）：

```bash
git init
git add .
git commit -m "init"
git branch -M main
git remote add origin https://github.com/你的用户名/smart-scale-ios.git
git push -u origin main
```

## 二、让它自己编译

推上去以后，打开仓库的 **Actions** 页签，会看到 `Build IPA` 正在跑，大约 5–8 分钟。

跑完点进这次运行，最下面的 **Artifacts** 里下载 `SmartScale-unsigned-ipa`，解开就是 `SmartScale-unsigned.ipa`。

（第一次要先点一次绿色的 "I understand my workflows, go ahead and enable them"。）

## 三、装到 iPhone

这个 ipa 是**没签名**的，得用工具自签：

- Windows：装 **Sideloadly**（sideloadly.io），插上 iPhone，把 ipa 拖进去，填你的 Apple ID，开始。
- 或者用 **AltStore**（需要 Windows 上跑 AltServer）。

自签的 App 有效期 **7 天**，到期重签一次即可（免费 Apple ID 的限制）。

## 四、装完要开两个权限

1. 第一次打开会问蓝牙权限，选允许。
2. 「我的」页点「请求授权」，把体重、体脂的写入权限勾上，HealthKit 才会生效。

## 五、注意

- 自签后 **HealthKit 有时会被系统禁用**（免费账号的 entitlements 限制），如果写入失败，说明是签名的问题，不是代码问题；用付费开发者账号签名就正常。
- 换 iPhone 型号/系统大版本后，`.github/workflows/build-ipa.yml` 里的 `macos-14` 可能要跟着改（GitHub 会下架旧镜像）。
