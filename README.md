# 星空计时器 · Flutter

这是 Processing 版星空计时器的 Android 移植。入口在 `lib/main.dart`。

```powershell
flutter pub get
flutter run
```

在「我的」中可以导入 Processing 版导出的 `StaryTimer_*.zip`。导入会替换当前数据，可以先用「导出数据」保留备份。旧备份没有屏幕尺寸记录，导入时按 1080 × 2400 的原版参考尺寸还原星星位置。

Flutter 版沿用 Android 应用 ID `com.starytimer.app`。若要覆盖安装旧版，需使用与旧版相同的签名。签名不同的情况下，可在旧版里先导出 ZIP，再在 Flutter 版导入。
