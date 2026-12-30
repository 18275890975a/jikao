# iOS 封装与打包说明（安规卡盒）

## 当前已完成（Windows 上能做的部分）

`ios/` 工程已经生成并完成配置：

- **Bundle ID**：`com.huaji.anGuiCardbox`（在 `ios/Runner.xcodeproj/project.pbxproj` 中；上架前建议改成你自己的唯一 ID）
- **App 显示名**：`安规卡盒`（`ios/Runner/Info.plist` → `CFBundleDisplayName`）
- **最低系统**：iOS 12.0（`IPHONEOS_DEPLOYMENT_TARGET = 12.0`，与 `file_picker` 要求一致）
- **屏幕方向**：iPhone 仅竖屏；iPad 支持四方向
- **App 图标**：`ios/Runner/Assets.xcassets/AppIcon.appiconset/` 全部尺寸（含 1024×1024）已替换为自制绿色卡片图标
- **启动图**：`ios/Runner/Assets.xcassets/LaunchImage.imageset/` 已替换，启动页背景改为品牌浅灰 `#F5F6F8`
- **Podfile**：`ios/Podfile` 已按 Flutter 3.29 模板生成，`platform :ios, '12.0'`
- **导出配置模板**：`ios/ExportOptions-development.plist`（真机开发）、`ios/ExportOptions-appstore.plist`（TestFlight / App Store）
- **云端构建**：`.github/workflows/build-ios-ipa.yml`、`codemagic.yaml`；本地 Mac 脚本 `scripts/build_ipa_unsigned_macos.sh`
- **非豁免加密声明**：`ITSAppUsesNonExemptEncryption = false`

> 图标和启动图可以用 `python tools/generate_ios_icons.py` 重新生成。

## 必须说明的限制

**当前开发机是 Windows，Flutter 的 iOS 编译、CocoaPods、Xcode Archive 和签名都只能在 macOS 上完成**，所以这里没有生成最终的 `.ipa` 文件。`ios/` 工程已可直接拷贝到 Mac 上继续打包，无需再生成工程。

## 在 Mac 上的打包步骤

### 1. 环境准备

- macOS + **Xcode 15 或更新版本**（先启动一次 Xcode 并同意协议、安装 iOS 平台组件）
- **Flutter 3.29.3**（或兼容的 3.29+），在终端确认 `flutter doctor`
- **CocoaPods**：`sudo gem install cocoapods`（或 `brew install cocoapods`）
- Apple Developer 账号（免费账号只能做 7 天真机调试；上架/TestFlight 需要付费账号）

### 2. 获取依赖

把整个项目目录拷贝到 Mac，然后在项目根目录执行：

```bash
flutter pub get
cd ios
pod install --repo-update
cd ..
```

如果 `pod install` 报错，可依次尝试：

```bash
sudo gem install cocoapods
pod repo update
flutter clean && flutter pub get
cd ios && pod install && cd ..
```

### 3. 打开 Xcode 配置签名

```bash
open ios/Runner.xcworkspace
```

> 必须打开 `Runner.xcworkspace`，不要打开 `Runner.xcodeproj`。

在 Xcode 中：

1. 左侧选择 **Runner** target → **Signing & Capabilities**
2. 勾选 **Automatically manage signing**
3. **Team** 选择你的 Apple Developer Team
4. **Bundle Identifier** 建议改成全球唯一的 ID，例如 `com.yourname.anguicardbox`（同时要改 `RunnerTests` 的 Bundle ID 前缀）
5. 连上 iPhone，在设备上信任开发者证书后，可直接选择真机/模拟器运行验证

### 4. 生成 IPA（两种方式任选其一）

#### 方式 A：命令行（推荐）

先把 `ios/ExportOptions-appstore.plist`（或 `ExportOptions-development.plist`）里的 `YOUR_TEAM_ID` 换成你的 Team ID（Apple Developer 后台 → Membership 可查看），然后：

```bash
# TestFlight / App Store 分发
flutter build ipa --release --export-options-plist=ios/ExportOptions-appstore.plist

# 或者：真机开发分发
flutter build ipa --release --export-options-plist=ios/ExportOptions-development.plist
```

产物位置：

- `build/ios/archive/Runner.xcarchive`
- `build/ios/ipa/` 下的 `.ipa` 文件

> 旧版 Xcode 若提示 `app-store-connect` 无效，把 plist 里的 `method` 改成 `app-store`；也支持 `ad-hoc`、`development`。

#### 方式 B：Xcode 图形界面

1. 顶部运行目标选择 **Any iOS Device (arm64)**
2. 菜单 **Product → Archive**
3. 在 **Organizer** 中选择刚刚的归档 → **Distribute App**
4. 按用途选择：
   - **TestFlight & App Store**（上架 / TestFlight）
   - **Ad Hoc**（指定设备安装）
   - **Development**（开发调试）
5. 导出 `.ipa`，或用 **Distribute App → App Store Connect** 直接上传

### 5. 上架 / TestFlight

1. 在 [App Store Connect](https://appstoreconnect.apple.com/) 创建 App，Bundle ID 与 Xcode 中一致
2. 上传 `.ipa`（Xcode Organizer 或 Transporter）
3. 填写隐私信息、截图等，提交审核或邀请测试

## 没有 Mac：云端 macOS 生成未签名 IPA（实际拿到 .ipa 的最快路径）

> 当前开发机为 Windows，`flutter build` 只提供 `apk` 与 `web`，**无法在本机编译出 iOS 的 .ipa**。如果暂时没有 Mac，可以用云端 macOS 运行器生成「未签名 IPA」，再在 Windows 上用 Apple ID 自签安装。

项目已内置两套云端配置，开箱即用：

- `.github/workflows/build-ios-ipa.yml`（GitHub Actions，推荐，公开仓库免费）
- `codemagic.yaml`（Codemagic，注册账号后可一键运行）
- 本地 Mac 脚本：`bash scripts/build_ipa_unsigned_macos.sh`

### 用 GitHub Actions 生成未签名 IPA

1. 在 GitHub 新建一个仓库（建议 Public，macOS 运行器免费时长更充裕）
2. 把整个项目上传/推送到该仓库（至少包含 `ios/`、`lib/`、`assets/`、`web/`、`pubspec.yaml`、`pubspec.lock`、`.github/`）
3. 打开仓库的 **Actions** → 选择 **Build unsigned iOS IPA** → **Run workflow**
4. 等待约 5–10 分钟，构建完成后在该次运行页面底部下载产物 **AnguiCardbox-unsigned-ipa**（一个 zip）
5. 解压得到 **`AnguiCardbox-unsigned.ipa`**

工作流实际执行的内容：

```bash
flutter pub get
cd ios && pod install --repo-update
flutter build ios --release --no-codesign
# 将 build/ios/iphoneos/Runner.app 放进 Payload/ 后 zip 成 .ipa
```

### 在 Windows 上安装未签名 IPA

未签名 IPA 需要自签后才能装到 iPhone，常用方式：

- **Sideloadly**（Windows 桌面工具）：连接 iPhone，选择 IPA，用你的 Apple ID 签名并安装
- **AltStore / SideStore**：同样使用你自己的 Apple ID 签名安装

注意：

- 免费 Apple ID 签名的应用通常 **7 天失效**，到期需重新签名；付费 Apple Developer 账号有效期更长
- iOS 16 及以上需要在 iPhone 的「设置 → 隐私与安全性 → 开发者模式」中打开开发者模式（按提示重启）
- 这种方式得到的不是 App Store 正式签名包，**不能直接上架/TestFlight**；上架仍需付费 Apple Developer 账号 + 正式签名（在 Mac 的 Xcode 或配置了证书的 Codemagic/GitHub Actions 中完成）

### 使用 Codemagic（可选）

1. 注册 [Codemagic](https://codemagic.io/)，连接你的 GitHub 仓库
2. 选择项目自带的 `codemagic.yaml`，运行 **iOS Unsigned IPA** 工作流
3. 构建结束后在 Artifacts 中下载 `AnguiCardbox-unsigned.ipa`
4. 同样用 Sideloadly / AltStore 自签安装；如果之后要正式发布，可在 Codemagic 中配置 Apple Developer 证书与 App Store Connect 集成来产出已签名 IPA

## 常见问题

| 问题 | 处理 |
| --- | --- |
| Windows 上执行 `flutter build ios` 报错 | 正常现象，iOS 构建仅支持 macOS |
| GitHub Actions 任务 1 秒内被取消、无日志、runner 为空 | 通常是 `runs-on` 指定的 macOS 镜像已退役（本项目最初用 `macos-14`，GitHub 已于 2026-11-02 退役，已改为 `macos-15`）。若 `macos-15` 仍立即取消，检查 **Settings → Billing & plans** 的付款方式/消费限额，或改用 Codemagic |
| `pod install` 失败 | 先 `flutter pub get` 生成 `ios/Flutter/Generated.xcconfig`；再 `pod repo update`；确认 CocoaPods 已安装 |
| 签名报错 / 没有 Team | Xcode → Runner → Signing & Capabilities 登录 Apple ID 并选择 Team；Bundle ID 不能与别人重复 |
| 真机无法安装 | 检查设备 UDID 是否包含在描述文件里（Ad Hoc）；或用 Development 方式 / 免费 Personal Team（7 天有效） |
| App 名称想改 | 修改 `ios/Runner/Info.plist` 的 `CFBundleDisplayName` |
| 版本号 | 修改 `pubspec.yaml` 的 `version: 1.0.0+1`（对应 CFBundleShortVersionString / CFBundleVersion） |
| 图标想换 | 替换 `ios/Runner/Assets.xcassets/AppIcon.appiconset/` 内的 PNG，或修改 `tools/generate_ios_icons.py` 后重新运行 |
| 没有 Mac | 可用 Codemagic / GitHub Actions 的 macOS 运行器云端打包，但签名需要 p12 证书与 provisioning profile；免费账号仍无法上架 |

## 与 Web 端的差异

- `web/sqlite3.wasm` 只用于 Web；iOS 上 Apkg 导入走 `sqlite3` 原生 FFI（由 `sqlite3_flutter_libs` 提供），无需 wasm。
- 应用数据保存在本机（`shared_preferences` + 内置资产），iOS 端同样离线可用。
- 文件导入（CSV / XLSX / Apkg）使用系统 Files 选择器，无需额外相册/相机权限。
