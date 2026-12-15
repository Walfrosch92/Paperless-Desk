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
    // Mit Menüleisten-Symbol läuft die App im Hintergrund weiter.
    return statusBar == nil
  }

  // Klick aufs Dock-Symbol bei ausgeblendetem Fenster: Fenster wieder zeigen.
  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool)
    -> Bool
  {
    if !flag, let window = mainFlutterWindow {
      window.makeKeyAndOrderFront(nil)
      NSApp.activate(ignoringOtherApps: true)
    }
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

    // Dokument aus der App in Finder/Mail … ziehen.
    let drag = FlutterMethodChannel(
      name: "paperless_desk/drag", binaryMessenger: controller.engine.binaryMessenger)
    drag.setMethodCallHandler { [weak self, weak controller] call, result in
      guard call.method == "startDrag",
        let args = call.arguments as? [String: Any],
        let path = args["path"] as? String,
        let view = controller?.view
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.dragSource = FileDragSource(path: path, view: view) { ok in
        result(ok)
        self?.dragSource = nil
      }
      self?.dragSource?.start()
    }
    dragChannel = drag

    // Symbol in der Menüleiste: Menü + Dateien darauf ziehen = hochladen.
    let tray = FlutterMethodChannel(
      name: "paperless_desk/tray", binaryMessenger: controller.engine.binaryMessenger)
    tray.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "show":
        if self.statusBar == nil {
          self.statusBar = StatusBarItem(
            onMenu: { id in tray.invokeMethod("menu", arguments: id) },
            onDrop: { paths in self.deliver(paths) })
        }
        self.statusBar?.update(args)
        result(nil)
      case "update":
        self.statusBar?.update(args)
        result(nil)
      case "hide":
        self.statusBar?.remove()
        self.statusBar = nil
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    trayChannel = tray

    // Finder: Rechtsklick → Dienste → „Zu Paperless hochladen“.
    NSApp.servicesProvider = self
    NSUpdateDynamicServices()

    // Weitere Fenster (Dokument in eigenem Fenster): dort alle Plugins registrieren.
    FlutterMultiWindowPlugin.setOnWindowCreatedCallback { controller in
      RegisterGeneratedPlugins(registry: controller)
    }
  }

  var dragChannel: FlutterMethodChannel?
  var dragSource: FileDragSource?
  var trayChannel: FlutterMethodChannel?
  var statusBar: StatusBarItem?

  /// Finder-Dienst (Info.plist → NSServices, NSMessage „uploadFiles“).
  @objc func uploadFiles(
    _ pboard: NSPasteboard, userData: String?,
    error: AutoreleasingUnsafeMutablePointer<NSString?>
  ) {
    let urls =
      pboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
      as? [URL] ?? []
    let paths = urls.map { $0.path }
    guard !paths.isEmpty else { return }
    NSApp.activate(ignoringOtherApps: true)
    deliver(paths)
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


/// Zieht eine Datei aus dem Flutter-Fenster heraus (Finder, Mail, Schreibtisch …).
class FileDragSource: NSObject, NSDraggingSource {
  let path: String
  weak var view: NSView?
  let done: (Bool) -> Void

  init(path: String, view: NSView, done: @escaping (Bool) -> Void) {
    self.path = path
    self.view = view
    self.done = done
  }

  func start() {
    // Maustaste schon losgelassen (Datei kam zu spät)? Dann nichts tun.
    guard let view = view, let window = view.window, NSEvent.pressedMouseButtons & 1 == 1 else {
      done(false)
      return
    }
    let loc = window.mouseLocationOutsideOfEventStream
    let event: NSEvent
    if let e = NSApp.currentEvent,
      e.type == .leftMouseDragged || e.type == .leftMouseDown, e.window == window
    {
      event = e
    } else if let e = NSEvent.mouseEvent(
      with: .leftMouseDragged, location: loc, modifierFlags: [],
      timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
      context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
    {
      event = e
    } else {
      done(false)
      return
    }
    let url = URL(fileURLWithPath: path)
    let item = NSDraggingItem(pasteboardWriter: url as NSURL)
    let icon = NSWorkspace.shared.icon(forFile: path)
    icon.size = NSSize(width: 48, height: 48)
    let p = view.convert(loc, from: nil)
    item.setDraggingFrame(NSRect(x: p.x - 24, y: p.y - 24, width: 48, height: 48), contents: icon)
    view.beginDraggingSession(with: [item], event: event, source: self)
  }

  func draggingSession(
    _ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext
  ) -> NSDragOperation {
    return context == .outsideApplication ? .copy : []
  }

  func draggingSession(
    _ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation
  ) {
    // Flutter hat das Loslassen nicht gesehen (es ging an das Ziel) – nachreichen.
    if let window = view?.window,
      let up = NSEvent.mouseEvent(
        with: .leftMouseUp, location: window.mouseLocationOutsideOfEventStream, modifierFlags: [],
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
        context: nil, eventNumber: 0, clickCount: 1, pressure: 0)
    {
      window.sendEvent(up)
    }
    done(operation != [])
  }
}

/// Symbol in der Menüleiste mit Menü; Dateien darauf ziehen lädt sie hoch.
class StatusBarItem: NSObject, NSWindowDelegate, NSDraggingDestination {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let onMenu: (String) -> Void
  let onDrop: ([String]) -> Void
  let menu = NSMenu()
  let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")

  init(onMenu: @escaping (String) -> Void, onDrop: @escaping ([String]) -> Void) {
    self.onMenu = onMenu
    self.onDrop = onDrop
    super.init()
    if let button = item.button {
      // Bildmarke (Monitor mit Blättern) als einfarbige Vorlage.
      let image = NSImage(named: "TrayIcon")
      image?.size = NSSize(width: 18, height: 18)
      image?.isTemplate = true
      image?.accessibilityDescription = "Paperless Desk"
      button.image = image
      button.window?.registerForDraggedTypes([.fileURL])
      button.window?.delegate = self
    }
    item.menu = menu
  }

  /// args: Beschriftungen (upload, scan, search, open, quit), status, active.
  func update(_ args: [String: Any]) {
    func label(_ k: String) -> String { args[k] as? String ?? k }
    menu.removeAllItems()
    for id in ["upload", "scan", "search"] {
      let m = NSMenuItem(title: label(id), action: #selector(pick(_:)), keyEquivalent: "")
      m.representedObject = id
      m.target = self
      menu.addItem(m)
    }
    menu.addItem(.separator())
    statusLine.title = args["status"] as? String ?? ""
    statusLine.isEnabled = false
    menu.addItem(statusLine)
    menu.addItem(.separator())
    for id in ["open", "quit"] {
      let m = NSMenuItem(title: label(id), action: #selector(pick(_:)), keyEquivalent: id == "quit" ? "q" : "")
      m.representedObject = id
      m.target = self
      menu.addItem(m)
    }
    let active = args["active"] as? Int ?? 0
    item.button?.title = active > 0 ? " \(active)" : ""
    item.button?.imagePosition = .imageLeading
  }

  @objc func pick(_ sender: NSMenuItem) {
    guard let id = sender.representedObject as? String else { return }
    if id == "quit" {
      NSApp.terminate(nil)
      return
    }
    NSApp.activate(ignoringOtherApps: true)
    onMenu(id)
  }

  func remove() {
    NSStatusBar.system.removeStatusItem(item)
  }

  // Dateien auf das Symbol ziehen.
  func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    item.button?.highlight(true)
    return .copy
  }

  func draggingExited(_ sender: NSDraggingInfo?) {
    item.button?.highlight(false)
  }

  func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    item.button?.highlight(false)
    let urls =
      sender.draggingPasteboard.readObjects(
        forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    let paths = urls.map { $0.path }
    guard !paths.isEmpty else { return false }
    NSApp.activate(ignoringOtherApps: true)
    onDrop(paths)
    return true
  }
}
