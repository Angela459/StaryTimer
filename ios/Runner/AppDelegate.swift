import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    let registry = engineBridge.pluginRegistry
    GeneratedPluginRegistrant.register(with: registry)
    if let registrar = registry.registrar(forPlugin: "StarStorage") {
      StarStorage.register(with: registrar)
      let updates = FlutterMethodChannel(
        name: "com.starytimer.app/updates", binaryMessenger: registrar.messenger())
      updates.setMethodCallHandler { call, result in
        switch call.method {
        case "version":
          result(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
        case "openReleases":
          let page = URL(string: "https://github.com/Angela459/StaryTimer/releases/latest")!
          UIApplication.shared.open(page) { opened in
            if opened {
              result(nil)
            } else {
              result(FlutterError(code: "browser", message: "无法打开发布页。", details: nil))
            }
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }
}
