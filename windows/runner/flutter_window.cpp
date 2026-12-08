#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

void FlutterWindow::SetCloaked(bool cloaked) {
  if (cloaked_ == cloaked) {
    return;
  }
  cloaked_ = cloaked;
  if (!cloaked) {
    KillTimer(GetHandle(), kUncloakTimer);
  }
  BOOL value = cloaked ? TRUE : FALSE;
  DwmSetWindowAttribute(GetHandle(), DWMWA_CLOAK, &value, sizeof(value));
}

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
  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  window_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "gcurl/window",
          &flutter::StandardMethodCodec::GetInstance());
  window_channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        HandleWindowCall(call, std::move(result));
      });

  // window_manager shows the window (with its saved bounds) before Dart has
  // drawn anything. Without a system title bar it would appear as an empty
  // rectangle, so keep it cloaked until the first frame is on screen. The timer
  // uncloaks it anyway if startup fails before a frame.
  SetCloaked(true);
  SetTimer(GetHandle(), kUncloakTimer, 5000, nullptr);
  flutter_controller_->engine()->SetNextFrameCallback(
      [this]() { SetCloaked(false); });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

namespace {

int64_t IntArg(const flutter::EncodableMap& args, const char* key) {
  auto it = args.find(flutter::EncodableValue(key));
  if (it == args.end()) return 0;
  if (auto v = std::get_if<int32_t>(&it->second)) return *v;
  if (auto v = std::get_if<int64_t>(&it->second)) return *v;
  if (auto v = std::get_if<double>(&it->second)) return static_cast<int64_t>(*v);
  return 0;
}

}  // namespace

void FlutterWindow::HandleWindowCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
  const std::string& method = call.method_name();
  if (method == "info") {
    // Windows 11: the system tracks the maximize button (Snap layouts).
    result->Success(flutter::EncodableValue(flutter::EncodableMap{
        {flutter::EncodableValue("snapLayouts"),
         flutter::EncodableValue(IsWindows11())},
    }));
  } else if (method == "maximizeButton" && args) {
    RECT rect{static_cast<LONG>(IntArg(*args, "left")),
              static_cast<LONG>(IntArg(*args, "top")),
              static_cast<LONG>(IntArg(*args, "right")),
              static_cast<LONG>(IntArg(*args, "bottom"))};
    SetMaximizeButton(rect);
    result->Success();
  } else if (method == "systemMenu" && args) {
    // From the view's physical pixels to the screen.
    POINT point{static_cast<LONG>(IntArg(*args, "x")),
                static_cast<LONG>(IntArg(*args, "y"))};
    ClientToScreen(flutter_controller_->view()->GetNativeWindow(), &point);
    ShowSystemMenu(point);
    result->Success();
  } else if (method == "toggleMaximize") {
    // A double click on gcurl's title bar. The window does not maximize while
    // the view holds the mouse capture (a button down).
    ReleaseCapture();
    HWND hwnd = GetHandle();
    PostMessage(hwnd, WM_SYSCOMMAND, IsZoomed(hwnd) ? SC_RESTORE : SC_MAXIMIZE,
                0);
    result->Success();
  } else if (method == "darkFrame" && args) {
    auto it = args->find(flutter::EncodableValue("dark"));
    const bool* dark =
        it == args->end() ? nullptr : std::get_if<bool>(&it->second);
    SetDarkFrame(dark != nullptr && *dark);
    result->Success();
  } else {
    result->NotImplemented();
  }
}

void FlutterWindow::OnMaximizeButton(int state) {
  if (window_channel_) {
    window_channel_->InvokeMethod(
        "maximizeButton", std::make_unique<flutter::EncodableValue>(state));
  }
}

void FlutterWindow::OnDestroy() {
  window_channel_ = nullptr;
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

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
    case WM_TIMER:
      if (wparam == kUncloakTimer) {
        SetCloaked(false);
        return 0;
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
