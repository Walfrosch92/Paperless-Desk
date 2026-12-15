#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <ole2.h>
#include <shellapi.h>
#include <shlobj.h>

#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"
#include "desktop_multi_window/desktop_multi_window_plugin.h"

namespace {

// Minimale Ziehquelle: Ablegen beim Loslassen, Abbruch mit Esc.
class FileDropSource : public IDropSource {
 public:
  HRESULT __stdcall QueryInterface(REFIID riid, void** ppv) override {
    if (riid == IID_IUnknown || riid == IID_IDropSource) {
      *ppv = static_cast<IDropSource*>(this);
      AddRef();
      return S_OK;
    }
    *ppv = nullptr;
    return E_NOINTERFACE;
  }
  ULONG __stdcall AddRef() override { return InterlockedIncrement(&ref_); }
  ULONG __stdcall Release() override {
    LONG r = InterlockedDecrement(&ref_);
    if (r == 0) delete this;
    return r;
  }
  HRESULT __stdcall QueryContinueDrag(BOOL escape, DWORD keys) override {
    if (escape) return DRAGDROP_S_CANCEL;
    if (!(keys & MK_LBUTTON)) return DRAGDROP_S_DROP;
    return S_OK;
  }
  HRESULT __stdcall GiveFeedback(DWORD) override {
    return DRAGDROP_S_USEDEFAULTCURSORS;
  }

 private:
  LONG ref_ = 1;
};

std::wstring Utf8ToWide(const std::string& s) {
  if (s.empty()) return std::wstring();
  int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), nullptr, 0);
  std::wstring w(n, 0);
  MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), &w[0], n);
  return w;
}

// Startet das Ziehen einer Datei. true = irgendwo abgelegt.
bool DragFileOut(const std::wstring& path, HWND flutter_view) {
  // Maustaste schon losgelassen (Datei kam zu spät)? Dann nichts tun.
  if (!(GetAsyncKeyState(VK_LBUTTON) & 0x8000)) return false;
  OleInitialize(nullptr);
  PIDLIST_ABSOLUTE pidl = ILCreateFromPathW(path.c_str());
  if (!pidl) return false;
  IShellFolder* parent = nullptr;
  PCUITEMID_CHILD child = nullptr;
  IDataObject* data = nullptr;
  bool ok = false;
  if (SUCCEEDED(SHBindToParent(pidl, IID_PPV_ARGS(&parent), &child)) &&
      SUCCEEDED(parent->GetUIObjectOf(nullptr, 1, &child, IID_IDataObject,
                                      nullptr,
                                      reinterpret_cast<void**>(&data)))) {
    auto* source = new FileDropSource();
    DWORD effect = DROPEFFECT_NONE;
    HRESULT hr = DoDragDrop(data, source, DROPEFFECT_COPY, &effect);
    ok = hr == DRAGDROP_S_DROP && effect != DROPEFFECT_NONE;
    source->Release();
    data->Release();
  }
  if (parent) parent->Release();
  ILFree(pidl);
  // Flutter hat das Loslassen nicht gesehen (es ging an das Ziel) – nachreichen,
  // sonst hält die Liste die Maus für gedrückt.
  if (flutter_view) {
    POINT pt;
    GetCursorPos(&pt);
    ScreenToClient(flutter_view, &pt);
    PostMessage(flutter_view, WM_LBUTTONUP, 0, MAKELPARAM(pt.x, pt.y));
  }
  return ok;
}

constexpr UINT kTrayMessage = WM_APP + 0x51;
constexpr UINT kTrayId = 1;

// Reihenfolge und Kennungen der Menüeinträge (0 = Trennlinie, -1 = Status).
const char* const kTrayItems[] = {"upload", "scan", "search", "-",
                                  "status", "-",    "open",   "quit"};

}  // namespace

void FlutterWindow::TrayApply(const flutter::EncodableMap& args, bool show) {
  tray_labels_.clear();
  int active = 0;
  for (const auto& [k, v] : args) {
    const auto* key = std::get_if<std::string>(&k);
    if (!key) continue;
    if (const auto* s = std::get_if<std::string>(&v)) {
      tray_labels_[*key] = Utf8ToWide(*s);
    } else if (const auto* n = std::get_if<int32_t>(&v)) {
      if (*key == "active") active = *n;
    }
  }
  std::wstring tip = L"Paperless Desk";
  if (active > 0) tip += L" \u2013 " + tray_labels_["status"];
  tray_icon_.cbSize = sizeof(tray_icon_);
  tray_icon_.hWnd = GetHandle();
  tray_icon_.uID = kTrayId;
  tray_icon_.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  tray_icon_.uCallbackMessage = kTrayMessage;
  if (!tray_icon_.hIcon) {
    tray_icon_.hIcon = static_cast<HICON>(LoadImage(
        GetModuleHandle(nullptr), MAKEINTRESOURCE(IDI_APP_ICON), IMAGE_ICON,
        GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), 0));
  }
  wcsncpy_s(tray_icon_.szTip, tip.c_str(), _TRUNCATE);
  if (show || !tray_shown_) {
    tray_shown_ = Shell_NotifyIconW(NIM_ADD, &tray_icon_) == TRUE;
  } else {
    Shell_NotifyIconW(NIM_MODIFY, &tray_icon_);
  }
}

void FlutterWindow::TrayHide() {
  if (!tray_shown_) return;
  Shell_NotifyIconW(NIM_DELETE, &tray_icon_);
  tray_shown_ = false;
}

void FlutterWindow::TrayShowMenu() {
  HMENU menu = CreatePopupMenu();
  if (!menu) return;
  UINT cmd = 1;
  for (const char* item : kTrayItems) {
    std::string id = item;
    if (id == "-") {
      AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
    } else {
      UINT flags = MF_STRING | (id == "status" ? MF_GRAYED : 0);
      AppendMenuW(menu, flags, cmd, tray_labels_[id].c_str());
    }
    cmd++;
  }
  POINT pt;
  GetCursorPos(&pt);
  HWND hwnd = GetHandle();
  SetForegroundWindow(hwnd);  // sonst schließt das Menü nicht beim Wegklicken
  UINT chosen = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_NONOTIFY | TPM_RIGHTBUTTON,
                               pt.x, pt.y, 0, hwnd, nullptr);
  DestroyMenu(menu);
  PostMessage(hwnd, WM_NULL, 0, 0);
  if (chosen >= 1 && chosen <= sizeof(kTrayItems) / sizeof(kTrayItems[0]) &&
      tray_channel_) {
    tray_channel_->InvokeMethod(
        "menu", std::make_unique<flutter::EncodableValue>(
                    std::string(kTrayItems[chosen - 1])));
  }
}

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  // Weitere Fenster (Dokument in eigenem Fenster): dort alle Plugins registrieren.
  DesktopMultiWindowSetWindowCreatedCallback([](void *controller) {
    auto *flutter_view_controller =
        reinterpret_cast<flutter::FlutterViewController *>(controller);
    RegisterPlugins(flutter_view_controller->engine());
  });

  files_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "paperless_desk/files",
          &flutter::StandardMethodCodec::GetInstance());
  drag_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "paperless_desk/drag",
          &flutter::StandardMethodCodec::GetInstance());
  drag_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() != "startDrag") {
          result->NotImplemented();
          return;
        }
        const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments());
        std::string path;
        if (args) {
          auto it = args->find(flutter::EncodableValue("path"));
          if (it != args->end()) {
            if (const auto* p = std::get_if<std::string>(&it->second)) path = *p;
          }
        }
        if (path.empty()) {
          result->Success(flutter::EncodableValue(false));
          return;
        }
        HWND view = flutter_controller_->view()->GetNativeWindow();
        bool ok = DragFileOut(Utf8ToWide(path), view);
        result->Success(flutter::EncodableValue(ok));
      });
  taskbar_created_ = RegisterWindowMessageW(L"TaskbarCreated");
  tray_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "paperless_desk/tray",
          &flutter::StandardMethodCodec::GetInstance());
  tray_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const auto& m = call.method_name();
        if (m == "hide") {
          TrayHide();
        } else if (m == "show" || m == "update") {
          const auto* args =
              std::get_if<flutter::EncodableMap>(call.arguments());
          if (args) TrayApply(*args, m == "show");
        } else {
          result->NotImplemented();
          return;
        }
        result->Success();
      });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  files_channel_ = nullptr;
  drag_channel_ = nullptr;
  TrayHide();
  if (tray_icon_.hIcon) DestroyIcon(tray_icon_.hIcon);
  tray_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  if (taskbar_created_ != 0 && message == taskbar_created_ && tray_shown_) {
    // Explorer wurde neu gestartet – Symbol wieder anlegen.
    Shell_NotifyIconW(NIM_ADD, &tray_icon_);
    return 0;
  }
  if (message == kTrayMessage) {
    UINT event = LOWORD(lparam);
    if (event == WM_LBUTTONDBLCLK && tray_channel_) {
      // Doppelklick holt das Fenster zurück.
      tray_channel_->InvokeMethod(
          "menu", std::make_unique<flutter::EncodableValue>(std::string("open")));
    } else if (event == WM_LBUTTONUP || event == WM_RBUTTONUP) {
      TrayShowMenu();
    }
    return 0;
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
    case WM_GETMINMAXINFO: {
      // Mindestgröße wie unter macOS (820 × 520, an die Skalierung angepasst).
      auto* info = reinterpret_cast<MINMAXINFO*>(lparam);
      const UINT dpi = ::GetDpiForWindow(hwnd);
      info->ptMinTrackSize.x = ::MulDiv(820, dpi, 96);
      info->ptMinTrackSize.y = ::MulDiv(520, dpi, 96);
      return 0;
    }
    case WM_COPYDATA: {
      // Weitere Instanz (Rechtsklick im Explorer) schickt Dateipfade.
      auto* cds = reinterpret_cast<COPYDATASTRUCT*>(lparam);
      if (cds == nullptr || cds->dwData != kPaperlessDeskCopyDataFiles) break;
      std::string joined;
      if (cds->lpData != nullptr && cds->cbData > 0) {
        joined.assign(static_cast<const char*>(cds->lpData), cds->cbData);
      }
      flutter::EncodableList paths;
      size_t start = 0;
      while (start <= joined.size()) {
        size_t end = joined.find('\n', start);
        if (end == std::string::npos) end = joined.size();
        if (end > start) {
          paths.push_back(flutter::EncodableValue(joined.substr(start, end - start)));
        }
        start = end + 1;
      }
      // Fenster nach vorn holen (auch aus der Taskleiste).
      // Auch wenn es im Hintergrund ausgeblendet ist (Infobereich).
      if (!::IsWindowVisible(hwnd)) ::ShowWindow(hwnd, SW_SHOW);
      if (::IsIconic(hwnd)) ::ShowWindow(hwnd, SW_RESTORE);
      ::SetForegroundWindow(hwnd);
      if (files_channel_ && !paths.empty()) {
        files_channel_->InvokeMethod(
            "openFiles", std::make_unique<flutter::EncodableValue>(paths));
      }
      return TRUE;
    }
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
