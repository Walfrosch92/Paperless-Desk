#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/encodable_value.h>

#include <shellapi.h>

#include <map>
#include <memory>
#include <string>

#include "win32_window.h"

// Kennung der WM_COPYDATA-Nachricht „Dateien hochladen“ (siehe main.cpp).
constexpr ULONG_PTR kPaperlessDeskCopyDataFiles = 0x5044534B;  // "PDSK"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Kanal „paperless_desk/files“: Dateien aus weiteren Instanzen an Dart.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> files_channel_;
  // Dokument aus der App in Explorer/Outlook … ziehen.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> drag_channel_;

  // Symbol im Infobereich der Taskleiste (Kanal „paperless_desk/tray“).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> tray_channel_;
  NOTIFYICONDATAW tray_icon_{};
  bool tray_shown_ = false;
  std::map<std::string, std::wstring> tray_labels_;
  UINT taskbar_created_ = 0;
  void TrayApply(const flutter::EncodableMap& args, bool show);
  void TrayHide();
  void TrayShowMenu();
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
