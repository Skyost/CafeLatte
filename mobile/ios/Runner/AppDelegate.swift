import Flutter
import StoreKit
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var eventClipboard: FlutterMethodChannel?

  /// Report changes without reading anything copied by another application.
  @objc private func clipboardChanged(_ notification: Notification) {
    eventClipboard?.invokeMethod("changed", arguments: nil)
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let clipboard = FlutterMethodChannel(
      name: "fr.cafelatte/event-clipboard",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    eventClipboard = clipboard
    clipboard.setMethodCallHandler { call, result in
      let board = UIPasteboard.general
      switch call.method {
      case "write":
        guard let text = call.arguments as? String else {
          result(FlutterError(code: "clipboard", message: "Expected event text", details: nil))
          return
        }
        let marker = "fr.cafelatte.event." + UUID().uuidString.lowercased()
        board.items = [["public.utf8-plain-text": text, marker: Data([1])]]
        result(marker)
      case "marker":
        guard let marker = call.arguments as? String, board.contains(pasteboardTypes: [marker]) else {
          result(nil)
          return
        }
        result(marker)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    for notification in [UIPasteboard.changedNotification, UIPasteboard.removedNotification] {
      NotificationCenter.default.addObserver(
        self, selector: #selector(clipboardChanged(_:)), name: notification, object: UIPasteboard.general
      )
    }
    // Read the App Store territory without configuring RevenueCat for another instance.
    let storefront = FlutterMethodChannel(
      name: "fr.cafelatte/storefront",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    storefront.setMethodCallHandler { call, result in
      guard call.method == "countryCode" else {
        result(FlutterMethodNotImplemented)
        return
      }
      Task { @MainActor in
        let current = await Storefront.current
        result(current?.countryCode)
      }
    }
  }
}
