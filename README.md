# 星空计时器 · StaryTimer

每完成一次专注，就点亮一颗星。支持番茄钟、正计时和倒计时。「星星总览」按任务分组，轻点定位，长按查看详情。

在「整理星星」里可手动拖动或[一键排序](docs/screenshots/arranged.png)，排序后可撤销。每个场景最多 60 颗，第 61 颗会自动放入新建的编号场景。

[下载 Android APK 和 iOS IPA](https://github.com/Angela459/StaryTimer/releases/latest) · IPA 未签名，需用 Apple 开发者证书签名后才能安装。

## 界面概览

| 专注计时 | 任务列表 | 时间统计 |
| :---: | :---: | :---: |
| ![番茄钟与星空](docs/screenshots/timer.png) | ![任务时长与完成次数](docs/screenshots/tasks.png) | ![各任务专注时长占比](docs/screenshots/statistics.png) |

| 整理星星 | 星星总览 | 我的 |
| :---: | :---: | :---: |
| ![原位高亮星星，支持一键排序](docs/screenshots/organizer.png) | ![按任务查看每颗星星](docs/screenshots/overview.png) | ![场景、更新与备份](docs/screenshots/account.png) |

「我的 → 自动更新」默认每天检查一次，也可手动检查。Android 确认后下载并校验安装包，iOS 可打开发布页。

在「我的」中可导出和恢复备份，导入会替换当前数据。

本地运行请依次执行 `flutter pub get` 和 `flutter run`。iOS 构建需要 macOS 和 Xcode。
