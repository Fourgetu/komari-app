# Komari Monitor App

基于 **Flutter 3** 开发的 [komari-monitor/komari](https://github.com/komari-monitor/komari) 纯原生跨平台服务器监控与运维客户端（支持 **Android** 与 **iOS 15.0+**）。

## 下载安装

前往 [Releases](https://github.com/Fourgetu/komari-app/releases) 下载对应平台安装包：

- **Android**：
  - **`app-arm64-v8a-release.apk`**（推荐，适用于绝大多数现代安卓手机，约 20 MB）
  - `app-armeabi-v7a-release.apk`（较老 32 位 ARM 设备）
  - `app-x86_64-release.apk`（模拟器 / x86 平板）
  - `app-release.apk`（全架构通用包）
- **iOS（最低支持 iOS 15.0）**：
  - **`komari-ios-unsigned.ipa`**（未签名安装包，已用 ldid 写入 App Group 权限，TrollStore 安装后桌面小组件可直接读取 App 数据；也可通过 AltStore、SideStore、Sideloadly 或 Xcode 自签安装，自签时需确保证书支持 App Group `group.com.komari.komariApp`）

> 首次打开后点击「**添加 Komari 站点**」输入你的自建服务端地址即可使用；支持访客免登、管理员账密（含 2FA TOTP）以及 `Bearer API Key` 三种方式。

## 核心特性

- **精修 `SAO v2.5.2` 原生视觉**：
  - 双层浅灰圆角分区容器（`监控总览` / `服务器集群`）+ 纯白浮起卡片 + 极光青绿配色 + 等宽数字（`tabular-nums`）。
  - **6 张自绘 HUD 微图 KPI 卡**（`CustomPainter`）：270° 圆弧资产仪表盘、三网丢包 `CT/CU/CM` 竖条、6 柱 CPU 均衡器、实时双线面积波浪图、7 柱今日流量小柱图、斜体 `SSS` 稳定性等级徽标。
  - **集群状态机架热力矩阵**：4 阶渐变热力格，按实时 CPU / 吞吐着色并标红离线节点，点击直达节点详情。
  - **精修服务器卡片**：2×2 指标网格（`CPU / 内存 / 磁盘 / 负载` 渐变条）、左右并排 `↑ 上行 / ↓ 下行` 实时速率与点状脉冲条、26 格分段剩余流量条、逐行 `三网延迟与丢包` 分段质量条、今日流量与峰值弹窗。
- **6 套内置原生皮肤（均含完整浅/深色 + 独立圆角/边框/热力阶梯）**：
  - `SAO 极光青绿`、`SAO 翡翠森林`、`PurCarte 晴空`、`Komari 官方极简`、`Cyber 赛博终端`、`Sakura 暖樱珊瑚`。
  - 支持读取服务端 `/api/public` 的 `theme` 字段**自动匹配皮肤**，也可通过顶栏 `🎨` 按钮或设置页**可视化缩略图一键热切换**。
  - 直接对接 Komari 后端标准 API（`/api/rpc2` JSON-RPC 2.0 + `/api/*` REST 兼容兜底），服务端切换任意网页主题均不会影响 APP 运行。
- **多站点与安全存储**：支持无限站点快速切换；API Key 与 `session_token` 通过 Android Keystore / iOS Keychain（`flutter_secure_storage`）加密存储，冷启动先渲染本地快照再增量同步。
- **节点详情图表**：系统 / 资源 / 网络三栏信息卡；`负载` 6 图（实时 / 1h / 4h / 1d / 7d）；`Ping` 多线路交互图（支持 **削峰平滑**、**断点连线**、**隐藏全部**与 P99 统计）。
- **管理员运维中心**：
  - 节点 CRUD & 一键复制 Linux Agent 安装命令。
  - 流量账期配置、手动校准与周期重置（Komari v1.6+）。
  - Ping 探测任务管理（ICMP / TCP / HTTP）。
  - 批量远程命令执行（支持敏感操作二次 2FA TOTP 弹窗）与输出历史查看。
  - 服务端离线通知开关 / 宽限期、审计日志检索、活跃会话管理。
- **Android & iOS 15+ 系统集成**：
  - **双桌面小组件**：Android AppWidget 与 iOS **WidgetKit**（`Komari 集群总览` + `Komari 单节点状态`，支持 `komari://` Deep Link 直达详情，自适应浅/深色）。
  - **后台巡检告警**：Android 基于 `WorkManager`、iOS 基于 `BGAppRefreshTask` + 本地通知（内置去重冷却，并同步刷新小组件）。

## 本地开发与构建

```bash
flutter pub get
flutter analyze
flutter test

# Android APK
flutter build apk --release
# 按 ABI 分包减小体积：
flutter build apk --release --split-per-abi

# iOS（最低支持 iOS 15.0，需 macOS + Xcode）
flutter build ios --release --no-codesign
# 真机签名打包可使用 Xcode 打开 ios/Runner.xcworkspace 配置 Team 后 Archive
```

## 自动构建（GitHub Actions）

已内置 [.github/workflows/build-android.yml](.github/workflows/build-android.yml) 与 [.github/workflows/build-ios.yml](.github/workflows/build-ios.yml)：
- 推送 `main` 或提 PR 时自动运行 `flutter analyze`、`flutter test` 并产出 Android APK 与未签名 iOS IPA Artifact。
- 推送 `v*` 标签（如 `git tag v1.2.1 && git push origin v1.2.1`）时自动发布 GitHub Release 并附带全量 APK 与 `komari-ios-unsigned.ipa`。
