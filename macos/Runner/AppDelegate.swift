import Cocoa
import FlutterMacOS
import ImageCaptureCore
import Quartz
import desktop_multi_window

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

    // Scannen über Image Capture (Fenster mit Scannerauswahl und -vorschau).
    let scan = FlutterMethodChannel(
      name: "paperless_desk/scan", binaryMessenger: controller.engine.binaryMessenger)
    scan.setMethodCallHandler { [weak self] call, result in
      if call.method == "scan" {
        let args = call.arguments as? [String: Any]
        let title = args?["title"] as? String ?? "Scan"
        self?.scanner = ScanPanel(title: title) { paths in
          result(paths)
          self?.scanner = nil
        }
        self?.scanner?.show()
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    scanChannel = scan

    // Weitere Fenster (Dokument in eigenem Fenster): dort alle Plugins registrieren.
    FlutterMultiWindowPlugin.setOnWindowCreatedCallback { controller in
      RegisterGeneratedPlugins(registry: controller)
    }
  }

  var scanChannel: FlutterMethodChannel?
  var scanner: ScanPanel?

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


/// Scan-Fenster mit Image Capture: links die gefundenen Scanner, rechts die
/// Steuerung des gewählten Scanners. Jede gescannte Datei (PDF) wird gesammelt;
/// beim Schließen gehen die Pfade an Flutter.
final class ScanPanel: NSObject, NSWindowDelegate, IKDeviceBrowserViewDelegate, IKScannerDeviceViewDelegate {
  private let window: NSWindow
  private let browser = IKDeviceBrowserView()
  private let scannerView = IKScannerDeviceView()
  private let done: ([String]) -> Void
  private var files: [String] = []
  private var finished = false
  private let folder: URL

  init(title: String, done: @escaping ([String]) -> Void) {
    self.done = done
    folder = FileManager.default.temporaryDirectory
      .appendingPathComponent("PaperlessDeskScan-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 900, height: 620),
      styleMask: [.titled, .closable, .resizable],
      backing: .buffered, defer: false)
    super.init()
    window.title = title
    window.isReleasedWhenClosed = false
    window.delegate = self

    browser.delegate = self
    browser.displaysLocalScanners = true
    browser.displaysNetworkScanners = true
    browser.displaysLocalCameras = false
    browser.displaysNetworkCameras = false
    browser.mode = .table

    scannerView.delegate = self
    scannerView.transferMode = .fileBased
    scannerView.downloadsDirectory = folder
    scannerView.documentName = "Scan"
    scannerView.hasDisplayModeSimple = true
    scannerView.hasDisplayModeAdvanced = true

    let split = NSSplitView(frame: window.contentView!.bounds)
    split.isVertical = true
    split.dividerStyle = .thin
    split.autoresizingMask = [.width, .height]
    browser.frame = NSRect(x: 0, y: 0, width: 240, height: 620)
    scannerView.frame = NSRect(x: 0, y: 0, width: 660, height: 620)
    split.addArrangedSubview(browser)
    split.addArrangedSubview(scannerView)
    window.contentView?.addSubview(split)
  }

  func show() {
    window.center()
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  // Scanner gewählt → in der Scan-Ansicht anzeigen, Ausgabe als PDF.
  func deviceBrowserView(_ deviceBrowserView: IKDeviceBrowserView, selectionDidChange device: ICDevice?) {
    guard let scanner = device as? ICScannerDevice else { return }
    scanner.transferMode = .fileBased
    scanner.downloadsDirectory = folder
    scanner.documentName = "Scan"
    scanner.documentUTI = "com.adobe.pdf"
    scannerView.scannerDevice = scanner
  }

  func deviceBrowserView(_ deviceBrowserView: IKDeviceBrowserView, didEncounterError error: Error) {}

  func scannerDeviceView(_ scannerDeviceView: IKScannerDeviceView, didScanTo url: URL?, fileData data: Data?, error: Error?) {
    if let url = url { files.append(url.path) }
  }

  func scannerDeviceView(_ scannerDeviceView: IKScannerDeviceView, didEncounterError error: Error) {}

  func windowWillClose(_ notification: Notification) {
    guard !finished else { return }
    finished = true
    done(files)
  }
}
