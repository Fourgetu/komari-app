# Komari Monitor App

[![Release](https://img.shields.io/github/v/release/Fourgetu/komari-app?label=Release)](https://github.com/Fourgetu/komari-app/releases)
![Flutter](https://img.shields.io/badge/Flutter-3-02569B?logo=flutter)
![Android](https://img.shields.io/badge/Android-APK-3DDC84?logo=android&logoColor=white)
![iOS](https://img.shields.io/badge/iOS-15.0%2B-000000?logo=apple)

基于 **Flutter 3** 开发的 [komari-monitor/komari](https://github.com/komari-monitor/komari) 原生跨平台服务器监控与运维客户端，支持 **Android** 与 **iOS 15.0+**。连上你自建的 Komari 面板，就能在手机上实时查看节点负载、三网延迟与流量，并管理整个集群。

## 截图

### Android

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/android/overview.webp" width="200" alt="Android 监控总览"></td>
    <td align="center"><img src="docs/screenshots/android/server-cards.webp" width="200" alt="Android 服务器卡片"></td>
    <td align="center"><img src="docs/screenshots/android/nodes.webp" width="200" alt="Android 节点列表"></td>
    <td align="center"><img src="docs/screenshots/android/node-detail.webp" width="200" alt="Android 节点详情图表"></td>
  </tr>
  <tr>
    <td align="center">监控总览 · 集群热力矩阵</td>
    <td align="center">服务器卡片 · 三网延迟与丢包</td>
    <td align="center">节点列表（紧凑模式）</td>
    <td align="center">节点详情 · 负载图表</td>
  </tr>
</table>

### iOS

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/ios/widgets.webp" width="160" alt="iOS 桌面小组件"></td>
    <td align="center"><img src="docs/screenshots/ios/overview.webp" width="160" alt="iOS 监控总览"></td>
    <td align="center"><img src="docs/screenshots/ios/server-cards.webp" width="160" alt="iOS 服务器卡片"></td>
    <td align="center"><img src="docs/screenshots/ios/node-detail.webp" width="160" alt="iOS 节点详情图表"></td>
    <td align="center"><img src="docs/screenshots/ios/overview-dark.webp" width="160" alt="iOS 监控总览（深色）"></td>
  </tr>
  <tr>
    <td align="center">桌面小组件（单节点 / 集群）</td>
    <td align="center">监控总览</td>
    <td align="center">服务器卡片 · 三网延迟与丢包</td>
    <td align="center">节点详情 · 负载图表</td>
    <td align="center">监控总览（深色）</td>
  </tr>
</table>

## 下载安装

前往 [Releases](https://github.com/Fourgetu/komari-app/releases) 下载对应平台安装包：

- **Android**
  - **`app-arm64-v8a-release.apk`**：推荐，适用于绝大多数现代安卓手机（约 20 MB）
  - `app-armeabi-v7a-release.apk`：较老的 32 位 ARM 设备
  - `app-x86_64-release.apk`：模拟器 / x86 平板
  - `app-release.apk`：全架构通用包
- **iOS（最低 iOS 15.0）**
  - **`komari-ios-unsigned.ipa`**：未签名安装包，可通过 TrollStore、AltStore、SideStore、Sideloadly 或 Xcode 自签安装。TrollStore 安装可直接使用桌面小组件；其他方式需证书支持 App Group。

> 首次打开后点击「**添加 Komari 站点**」，输入自建服务端地址即可使用。支持三种登录方式：访客免登、管理员账密（含 2FA TOTP）、`Bearer API Key`。

## 主要功能

### 监控总览
- **问候语 + 6 张 KPI 卡**：资产总值 / 在线节点、三网丢包（`CT / CU / CM`）、平均 CPU、实时带宽、今日流量、稳定评分，每张卡都配有自绘微图（`CustomPainter`）。
- **集群状态热力矩阵**：按实时 CPU / 吞吐给每台机器着色，离线节点标红，点击直达节点详情。
- **到期提醒**：临近到期的服务器在顶部汇总，点击查看列表。

### 服务器卡片与节点列表
- **服务器卡片**：`CPU / 内存 / 磁盘 / 负载` 2×2 指标条（≥70% 标橙、≥88% 标红）；上下行实时速率；剩余流量分段条；逐行显示三网延迟与丢包；在线时长与到期天数。
- **节点列表**：支持按地区筛选、按名称 / 地区 / 系统 / 标签搜索，按权重、CPU、内存、网速、流量、延迟、到期时间等排序；可在「详细卡片」与「紧凑列表」间切换。

### 节点详情
- 系统 / 资源 / 网络信息卡：今日流量、峰值速度、总流量与账期用量。
- **负载图表**：CPU、内存 & Swap、磁盘、网络速率、连接数、进程数，时间范围支持实时 / 1 小时 / 4 小时 / 1 天 / 7 天。
- **Ping 多线路图**：支持削峰平滑、断点连线、按线路显示 / 隐藏，并给出 Min / Avg / P99 / Max 统计。

### 管理员运维中心（登录管理员后可用）
- 节点增删改，一键复制 Linux Agent 安装命令。
- 流量账期配置、手动校准与周期重置（Komari v1.6+）。
- Ping 探测任务管理（ICMP / TCP / HTTP）。
- 批量远程命令执行（敏感操作需二次 2FA 验证）与输出历史。
- 离线通知开关 / 宽限期、审计日志检索、活跃会话管理。

### 系统集成
- **桌面小组件**：Android AppWidget 与 iOS WidgetKit，提供「集群总览」和「单节点状态」两种，点击可通过 `komari://` 链接直达对应页面。iOS 长按小组件可分别选择要显示的节点。
- **后台巡检告警**：Android 基于 `WorkManager`，iOS 基于 `BGAppRefreshTask`，配合本地通知推送离线 / 恢复上线、高 CPU、流量超阈值和临近到期提醒（内置去重冷却），并同步刷新小组件。
- **多站点与安全存储**：可添加任意多个站点并快速切换；API Key 与 `session_token` 存放在 Android Keystore / iOS Keychain 中；冷启动先显示本地快照，再增量同步。
- **皮肤**：内置 6 套皮肤，均含浅 / 深色；可根据服务端 `/api/public` 的 `theme` 字段自动匹配。

> 直接对接 Komari 后端标准 API（`/api/rpc2` JSON-RPC 2.0，并兼容 `/api/*` REST），服务端切换任意网页主题都不影响 App 使用。

## 分支说明

| 分支 | 用途 |
| --- | --- |
| `main` | 公共基线与文档 |
| [`android`](https://github.com/Fourgetu/komari-app/tree/android) | Android 版源码，发布标签 `vX.Y.Z-android` |
| [`ios`](https://github.com/Fourgetu/komari-app/tree/ios) | iOS 版源码（含 WidgetKit 小组件），发布标签 `vX.Y.Z-ios` |

两个平台的 UI 在各自分支上独立迭代，不交叉合并。需要某个版本的精确构建源码时，请使用对应平台的标签。

## 本地开发与构建

```bash
# 先切到目标平台分支
git checkout android   # 或 ios

flutter pub get
flutter analyze
flutter test

# Android APK
flutter build apk --release
# 按 ABI 分包减小体积：
flutter build apk --release --split-per-abi

# iOS（最低 iOS 15.0，需 macOS + Xcode）
flutter build ios --release --no-codesign
# 真机签名打包：用 Xcode 打开 ios/Runner.xcworkspace，配置 Team 后 Archive
```

## 自动构建（GitHub Actions）

- [`build-android.yml`](.github/workflows/build-android.yml)：推送到 `android` 分支或向其提 PR 时，运行 `flutter analyze` / `flutter test`，并产出全架构与按 ABI 分包的 APK。
- [`build-ios.yml`](.github/workflows/build-ios.yml)：推送到 `ios` 分支或向其提 PR 时，构建未签名的 `komari-ios-unsigned.ipa`。
- 两个工作流都支持在 Actions 页面手动触发（`workflow_dispatch`）。

## 致谢

komari-app 是 [komari-monitor/komari](https://github.com/komari-monitor/komari) 的第三方客户端，感谢 Komari 的作者与所有贡献者，也感谢 [Linux.do](https://linux.do) 社区。
