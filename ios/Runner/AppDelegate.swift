import Flutter
import UIKit
import UserNotifications
import WidgetKit
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
      AppDelegate.registerWidgetBridge(with: registry)
    }
    WorkmanagerPlugin.registerPeriodicTask(
      withIdentifier: "com.komari.komariApp.monitorCheck",
      earliestBeginInSeconds: NSNumber(value: 15 * 60)
    )
    WorkmanagerPlugin.registerLaunchHandlers()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    Self.registerWidgetBridge(with: engineBridge.pluginRegistry)
  }

  private static func registerWidgetBridge(with registry: FlutterPluginRegistry) {
    guard !registry.hasPlugin("KomariWidgetBridge"),
          let registrar = registry.registrar(forPlugin: "KomariWidgetBridge")
    else {
      return
    }

    let channel = FlutterMethodChannel(
      name: "com.komari.komariApp/widget_bridge",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      let groupId = "group.com.komari.komariApp"

      switch call.method {
      case "writeSnapshot":
        guard let arguments = call.arguments as? [String: Any],
              let json = arguments["json"] as? String
        else {
          result(
            FlutterError(
              code: "INVALID_ARGUMENTS",
              message: "Expected a JSON string.",
              details: nil
            )
          )
          return
        }
        guard let containerURL = FileManager.default
          .containerURL(forSecurityApplicationGroupIdentifier: groupId)
        else {
          result(
            FlutterError(
              code: "NO_GROUP",
              message: "App Group container is unavailable.",
              details: nil
            )
          )
          return
        }

        let snapshotURL = containerURL.appendingPathComponent("komari_widget.json")
        do {
          try json.write(to: snapshotURL, atomically: true, encoding: .utf8)
          WidgetCenter.shared.reloadAllTimelines()
          result(snapshotURL.path)
        } catch {
          result(
            FlutterError(
              code: "WRITE_FAILED",
              message: error.localizedDescription,
              details: nil
            )
          )
        }

      case "diagnose":
        let containerURL = FileManager.default
          .containerURL(forSecurityApplicationGroupIdentifier: groupId)
        let snapshotURL = containerURL?.appendingPathComponent("komari_widget.json")
        let snapshotExists = snapshotURL.map {
          FileManager.default.fileExists(atPath: $0.path)
        } ?? false
        var snapshotModified: Any = NSNull()
        if let snapshotURL,
           let attributes = try? FileManager.default.attributesOfItem(
             atPath: snapshotURL.path
           ),
           let modifiedAt = attributes[.modificationDate] as? Date
        {
          snapshotModified = ISO8601DateFormatter().string(from: modifiedAt)
        }

        let defaults = UserDefaults(suiteName: groupId)
        let ping = ISO8601DateFormatter().string(from: Date())
        defaults?.set(ping, forKey: "diag_ping")
        let defaultsRoundtrip =
          defaults?.synchronize() == true &&
          defaults?.string(forKey: "diag_ping") == ping

        var diagnostics: [String: Any] = [
          "groupContainerPath": NSNull(),
          "snapshotExists": snapshotExists,
          "snapshotModified": snapshotModified,
          "defaultsRoundtrip": defaultsRoundtrip,
          "defaultsNodeName": NSNull(),
          "widget_cluster_probe": AppDelegate.readProbe(
            source: "widget_cluster",
            containerURL: containerURL
          ),
          "widget_node_probe": AppDelegate.readProbe(
            source: "widget_node",
            containerURL: containerURL
          ),
          "widget_node_snapshot_probe": AppDelegate.readProbe(
            source: "widget_node_snapshot",
            containerURL: containerURL
          ),
          "intents_probe": AppDelegate.readProbe(
            source: "intents",
            containerURL: containerURL
          ),
        ]
        if let containerURL {
          diagnostics["groupContainerPath"] = containerURL.path
        }
        if let nodeName = defaults?.string(forKey: "node_name") {
          diagnostics["defaultsNodeName"] = nodeName
        }
        result(diagnostics)

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func readProbe(source: String, containerURL: URL?) -> Any {
    guard let containerURL else { return NSNull() }
    let probeURL = containerURL.appendingPathComponent("widget_probe_\(source).json")
    guard let data = try? Data(contentsOf: probeURL),
          let object = try? JSONSerialization.jsonObject(with: data),
          let probe = object as? [String: Any]
    else {
      return NSNull()
    }
    return probe
  }
}
