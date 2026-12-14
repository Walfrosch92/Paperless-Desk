import Cocoa
import FlutterMacOS

/// Dateien, die macOS der App übergibt (aufs Dock-Symbol gezogen, „Öffnen
/// mit“ …), gehen über den Kanal „paperless_desk/files“ an Flutter. Kommen sie, bevor
/// Flutter läuft (App wurde gerade erst durch das Ablegen gestartet), werden
/// sie gesammelt und mit „takePending“ abgeholt.
@main
class AppDelegate: FlutterAppDelegate {
  var filesChannel: FlutterMethodChannel?
  var pendingFiles: [String] = []

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  override func application(_ application: NSApplication, open urls: [URL]) {
    let paths = urls.filter { $0.isFileURL }.map { $0.path }
    guard !paths.isEmpty else { return }
    deliver(paths)
  }

  func attach(to controller: FlutterViewController) {
    let channel = FlutterMethodChannel(
      name: "paperless_desk/files", binaryMessenger: controller.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "takePending" {
        let files = self?.pendingFiles ?? []
        self?.pendingFiles = []
        self?.markFlutterReady()
        result(files)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    filesChannel = channel
  }

  private var flutterReady = false

  private func deliver(_ paths: [String]) {
    NSApp.activate(ignoringOtherApps: true)
    if let channel = filesChannel, flutterReady {
      channel.invokeMethod("openFiles", arguments: paths)
    } else {
      pendingFiles.append(contentsOf: paths)
    }
  }

  /// Flutter hat „takePending“ einmal aufgerufen → ab jetzt direkt senden.
  func markFlutterReady() { flutterReady = true }
}
