#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <string>

#include "flutter_window.h"
#include "utils.h"

namespace {

// Muss zu kWindowClassName in win32_window.cpp passen.
constexpr const wchar_t kWindowClass[] = L"PAPERLESS_DESK_MAIN_WINDOW";
constexpr const wchar_t kMutexName[] = L"Local\\Walfrosch92.PaperlessDesk.SingleInstance";

// Läuft Paperless Desk schon? Dann die Dateien (UTF-8, durch \n getrennt) per
// WM_COPYDATA an das offene Fenster schicken. Der Explorer startet beim
// Rechtsklick auf mehrere Dateien für jede Datei einen eigenen Prozess –
// die ersten Instanzen haben ihr Fenster evtl. noch nicht erstellt, daher
// bis zu 10 s warten.
bool ForwardToRunningInstance(const std::vector<std::string>& args) {
  HWND target = nullptr;
  for (int i = 0; i < 100 && target == nullptr; ++i) {
    target = ::FindWindowW(kWindowClass, nullptr);
    if (target == nullptr) ::Sleep(100);
  }
  if (target == nullptr) return false;

  std::string joined;
  for (const auto& a : args) {
    if (!joined.empty()) joined += '\n';
    joined += a;
  }
  DWORD pid = 0;
  ::GetWindowThreadProcessId(target, &pid);
  ::AllowSetForegroundWindow(pid);

  COPYDATASTRUCT cds;
  cds.dwData = kPaperlessDeskCopyDataFiles;
  cds.cbData = static_cast<DWORD>(joined.size());
  cds.lpData = joined.empty() ? nullptr : const_cast<char*>(joined.data());
  DWORD_PTR result = 0;
  ::SendMessageTimeoutW(target, WM_COPYDATA, 0,
                        reinterpret_cast<LPARAM>(&cds), SMTO_ABORTIFHUNG,
                        5000, &result);
  return true;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  std::vector<std::string> command_line_arguments = GetCommandLineArguments();

  // Nur eine Instanz: weitere Starts reichen ihre Dateien weiter.
  HANDLE mutex = ::CreateMutexW(nullptr, TRUE, kMutexName);
  if (mutex != nullptr && ::GetLastError() == ERROR_ALREADY_EXISTS) {
    if (ForwardToRunningInstance(command_line_arguments)) {
      ::CloseHandle(mutex);
      return EXIT_SUCCESS;
    }
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");
  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(80, 60);
  Win32Window::Size size(1360, 860);
  if (!window.Create(L"Paperless Desk", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  if (mutex != nullptr) ::CloseHandle(mutex);
  return EXIT_SUCCESS;
}
