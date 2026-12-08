#include "win32_window.h"

#include <commctrl.h>
#include <dwmapi.h>
#include <flutter_windows.h>
#include <shellapi.h>
#include <windowsx.h>

#include "resource.h"

namespace {

/// Window attribute that enables dark mode window decorations.
///
/// Redefined in case the developer's machine has a Windows SDK older than
/// version 10.0.22000.0.
/// See: https://docs.microsoft.com/windows/win32/api/dwmapi/ne-dwmapi-dwmwindowattribute
#ifndef DWMWA_USE_IMMERSIVE_DARK_MODE
#define DWMWA_USE_IMMERSIVE_DARK_MODE 20
#endif

constexpr const wchar_t kWindowClassName[] = L"FLUTTER_RUNNER_WIN32_WINDOW";

/// Registry key for app theme preference.
///
/// A value of 0 indicates apps should use dark mode. A non-zero or missing
/// value indicates apps should use light mode.
constexpr const wchar_t kGetPreferredBrightnessRegKey[] =
  L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize";
constexpr const wchar_t kGetPreferredBrightnessRegValue[] = L"AppsUseLightTheme";

// The number of Win32Window objects that currently exist.
static int g_active_window_count = 0;

using EnableNonClientDpiScaling = BOOL __stdcall(HWND hwnd);

// Scale helper to convert logical scaler values to physical using passed in
// scale factor
int Scale(int source, double scale_factor) {
  return static_cast<int>(source * scale_factor);
}

// Dynamically loads the |EnableNonClientDpiScaling| from the User32 module.
// This API is only needed for PerMonitor V1 awareness mode.
void EnableFullDpiSupportIfAvailable(HWND hwnd) {
  HMODULE user32_module = LoadLibraryA("User32.dll");
  if (!user32_module) {
    return;
  }
  auto enable_non_client_dpi_scaling =
      reinterpret_cast<EnableNonClientDpiScaling*>(
          GetProcAddress(user32_module, "EnableNonClientDpiScaling"));
  if (enable_non_client_dpi_scaling != nullptr) {
    enable_non_client_dpi_scaling(hwnd);
  }
  FreeLibrary(user32_module);
}

// An auto-hiding taskbar shows only when the mouse reaches the screen edge it
// hides on; a maximized window covering that edge entirely is taken for a full
// screen one and keeps it hidden. Leave it 2 pixels, as Chromium and Windows
// Terminal do.
void LeaveAutoHideTaskbarEdge(HWND window, RECT& client) {
  APPBARDATA state{sizeof(state)};
  if ((SHAppBarMessage(ABM_GETSTATE, &state) & ABS_AUTOHIDE) == 0) {
    return;
  }
  MONITORINFO monitor{sizeof(monitor)};
  if (!GetMonitorInfo(MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST),
                      &monitor)) {
    return;
  }
  auto hides_on = [&](UINT edge) {
    APPBARDATA bar{sizeof(bar)};
    bar.uEdge = edge;
    bar.rc = monitor.rcMonitor;
    return SHAppBarMessage(ABM_GETAUTOHIDEBAREX, &bar) != 0;
  };
  constexpr int kGap = 2;
  if (hides_on(ABE_BOTTOM)) {
    client.bottom -= kGap;
  } else if (hides_on(ABE_TOP)) {
    client.top += kGap;
  } else if (hides_on(ABE_LEFT)) {
    client.left += kGap;
  } else if (hides_on(ABE_RIGHT)) {
    client.right -= kGap;
  }
}

// Icons currently assigned to the window (owned; destroyed when replaced).
HICON g_big_icon = nullptr;
HICON g_small_icon = nullptr;

// Sets the window's big (taskbar, Alt+Tab) and small (title bar) icons at the
// exact pixel sizes for |dpi|. LoadImage then picks the matching image from
// the multi-size app_icon.ico instead of scaling a single large one, which is
// what made small icons blurry. LoadIcon in the window class is not DPI-aware.
void UpdateWindowIcons(HWND hwnd, UINT dpi) {
  HINSTANCE instance = GetModuleHandle(nullptr);
  const int big_size = GetSystemMetricsForDpi(SM_CXICON, dpi);
  const int small_size = GetSystemMetricsForDpi(SM_CXSMICON, dpi);
  HICON big_icon = static_cast<HICON>(LoadImage(
      instance, MAKEINTRESOURCE(IDI_APP_ICON), IMAGE_ICON, big_size, big_size, 0));
  HICON small_icon = static_cast<HICON>(LoadImage(
      instance, MAKEINTRESOURCE(IDI_APP_ICON), IMAGE_ICON, small_size, small_size, 0));
  if (big_icon) {
    SendMessage(hwnd, WM_SETICON, ICON_BIG, reinterpret_cast<LPARAM>(big_icon));
    if (g_big_icon) DestroyIcon(g_big_icon);
    g_big_icon = big_icon;
  }
  if (small_icon) {
    SendMessage(hwnd, WM_SETICON, ICON_SMALL,
                reinterpret_cast<LPARAM>(small_icon));
    if (g_small_icon) DestroyIcon(g_small_icon);
    g_small_icon = small_icon;
  }
}

}  // namespace

// Manages the Win32Window's window class registration.
class WindowClassRegistrar {
 public:
  ~WindowClassRegistrar() = default;

  // Returns the singleton registrar instance.
  static WindowClassRegistrar* GetInstance() {
    if (!instance_) {
      instance_ = new WindowClassRegistrar();
    }
    return instance_;
  }

  // Returns the name of the window class, registering the class if it hasn't
  // previously been registered.
  const wchar_t* GetWindowClass();

  // Unregisters the window class. Should only be called if there are no
  // instances of the window.
  void UnregisterWindowClass();

 private:
  WindowClassRegistrar() = default;

  static WindowClassRegistrar* instance_;

  bool class_registered_ = false;
};

WindowClassRegistrar* WindowClassRegistrar::instance_ = nullptr;

const wchar_t* WindowClassRegistrar::GetWindowClass() {
  if (!class_registered_) {
    WNDCLASS window_class{};
    window_class.hCursor = LoadCursor(nullptr, IDC_ARROW);
    window_class.lpszClassName = kWindowClassName;
    window_class.style = CS_HREDRAW | CS_VREDRAW;
    window_class.cbClsExtra = 0;
    window_class.cbWndExtra = 0;
    window_class.hInstance = GetModuleHandle(nullptr);
    window_class.hIcon =
        LoadIcon(window_class.hInstance, MAKEINTRESOURCE(IDI_APP_ICON));
    window_class.hbrBackground = 0;
    window_class.lpszMenuName = nullptr;
    window_class.lpfnWndProc = Win32Window::WndProc;
    RegisterClass(&window_class);
    class_registered_ = true;
  }
  return kWindowClassName;
}

void WindowClassRegistrar::UnregisterWindowClass() {
  UnregisterClass(kWindowClassName, nullptr);
  class_registered_ = false;
}

Win32Window::Win32Window() {
  ++g_active_window_count;
}

Win32Window::~Win32Window() {
  --g_active_window_count;
  Destroy();
}

bool Win32Window::Create(const std::wstring& title,
                         const Point& origin,
                         const Size& size) {
  Destroy();

  const wchar_t* window_class =
      WindowClassRegistrar::GetInstance()->GetWindowClass();

  const POINT target_point = {static_cast<LONG>(origin.x),
                              static_cast<LONG>(origin.y)};
  HMONITOR monitor = MonitorFromPoint(target_point, MONITOR_DEFAULTTONEAREST);
  UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
  double scale_factor = dpi / 96.0;

  HWND window = CreateWindow(
      window_class, title.c_str(), WS_OVERLAPPEDWINDOW,
      Scale(origin.x, scale_factor), Scale(origin.y, scale_factor),
      Scale(size.width, scale_factor), Scale(size.height, scale_factor),
      nullptr, nullptr, GetModuleHandle(nullptr), this);

  if (!window) {
    return false;
  }

  UpdateTheme(window);
  UpdateWindowIcons(window, GetDpiForWindow(window));
  // Recompute the frame now that WM_NCCALCSIZE is ours.
  SetWindowPos(window, nullptr, 0, 0, 0, 0,
               SWP_FRAMECHANGED | SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER |
                   SWP_NOACTIVATE);
  UpdateFrame();

  return OnCreate();
}

bool Win32Window::Show() {
  return ShowWindow(window_handle_, SW_SHOWNORMAL);
}

// static
LRESULT CALLBACK Win32Window::WndProc(HWND const window,
                                      UINT const message,
                                      WPARAM const wparam,
                                      LPARAM const lparam) noexcept {
  if (message == WM_NCCREATE) {
    auto window_struct = reinterpret_cast<CREATESTRUCT*>(lparam);
    SetWindowLongPtr(window, GWLP_USERDATA,
                     reinterpret_cast<LONG_PTR>(window_struct->lpCreateParams));

    auto that = static_cast<Win32Window*>(window_struct->lpCreateParams);
    EnableFullDpiSupportIfAvailable(window);
    that->window_handle_ = window;
  } else if (Win32Window* that = GetThisFromHandle(window)) {
    return that->MessageHandler(window, message, wparam, lparam);
  }

  return DefWindowProc(window, message, wparam, lparam);
}

LRESULT
Win32Window::MessageHandler(HWND hwnd,
                            UINT const message,
                            WPARAM const wparam,
                            LPARAM const lparam) noexcept {
  switch (message) {
    case WM_DESTROY:
      window_handle_ = nullptr;
      Destroy();
      if (quit_on_close_) {
        PostQuitMessage(0);
      }
      return 0;

    case WM_DPICHANGED: {
      auto newRectSize = reinterpret_cast<RECT*>(lparam);
      LONG newWidth = newRectSize->right - newRectSize->left;
      LONG newHeight = newRectSize->bottom - newRectSize->top;

      SetWindowPos(hwnd, nullptr, newRectSize->left, newRectSize->top, newWidth,
                   newHeight, SWP_NOZORDER | SWP_NOACTIVATE);
      UpdateWindowIcons(hwnd, HIWORD(wparam));

      return 0;
    }
    case WM_SIZE: {
      UpdateFrame();
      RECT rect = GetClientArea();
      if (child_content_ != nullptr) {
        // Size and position the child window.
        MoveWindow(child_content_, rect.left, rect.top, rect.right - rect.left,
                   rect.bottom - rect.top, TRUE);
      }
      if (TopBorder() > 0) {
        RECT top;
        GetClientRect(hwnd, &top);
        top.bottom = top.top + TopBorder();
        InvalidateRect(hwnd, &top, FALSE);
      }
      return 0;
    }

    case WM_NCCALCSIZE: {
      if (!wparam) {
        break;
      }
      // The system frame on three sides; none at the top, where gcurl's title
      // bar starts at the window's edge.
      auto params = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam);
      const LONG top = params->rgrc[0].top;
      LRESULT result = DefWindowProc(hwnd, message, wparam, lparam);
      if (result != 0) {
        return result;
      }
      params->rgrc[0].top = top;
      if (IsZoomed(hwnd)) {
        // A maximized window reaches past the screen by its frame on every
        // side: keep the title bar on screen.
        params->rgrc[0].top += ResizeBorder();
        LeaveAutoHideTaskbarEdge(hwnd, params->rgrc[0]);
      }
      return 0;
    }

    case WM_NCHITTEST: {
      // The left, right and bottom edges are the system's.
      LRESULT hit = DefWindowProc(hwnd, message, wparam, lparam);
      if (hit != HTCLIENT) {
        return hit;
      }
      return HitTest({GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)});
    }

    case WM_PAINT: {
      // Windows 10: the client area's top row stays transparent black, where
      // DWM draws the frame's top edge (in the accent color when Windows
      // shows it on title bars).
      if (TopBorder() == 0) {
        break;
      }
      PAINTSTRUCT paint;
      HDC dc = BeginPaint(hwnd, &paint);
      RECT top;
      GetClientRect(hwnd, &top);
      top.bottom = top.top + TopBorder();
      FillRect(dc, &top, static_cast<HBRUSH>(GetStockObject(BLACK_BRUSH)));
      EndPaint(hwnd, &paint);
      return 0;
    }

    // The maximize button on Windows 11 (HitTest): the system tracks it, the
    // hosted content draws it from OnMaximizeButton.
    case WM_NCMOUSEMOVE:
      if (wparam == HTMAXBUTTON) {
        if (!tracking_nonclient_) {
          TRACKMOUSEEVENT track{sizeof(track), TME_LEAVE | TME_NONCLIENT,
                                hwnd, 0};
          tracking_nonclient_ = TrackMouseEvent(&track) != FALSE;
        }
        SetMaximizeState(maximize_pressed_ ? 2 : 1);
      } else {
        maximize_pressed_ = false;
        SetMaximizeState(0);
      }
      break;

    case WM_NCMOUSELEAVE:
      tracking_nonclient_ = false;
      maximize_pressed_ = false;
      SetMaximizeState(0);
      break;

    case WM_NCLBUTTONDOWN:
    case WM_NCLBUTTONDBLCLK:
      if (wparam == HTMAXBUTTON) {
        // Not to DefWindowProc: it would track and paint a button of its own.
        maximize_pressed_ = true;
        SetMaximizeState(2);
        return 0;
      }
      break;

    case WM_NCLBUTTONUP:
      if (wparam == HTMAXBUTTON) {
        const bool clicked = maximize_pressed_;
        maximize_pressed_ = false;
        SetMaximizeState(1);
        if (clicked) {
          PostMessage(hwnd, WM_SYSCOMMAND,
                      IsZoomed(hwnd) ? SC_RESTORE : SC_MAXIMIZE, 0);
        }
        return 0;
      }
      break;

    case WM_NCRBUTTONDOWN:
    case WM_NCRBUTTONUP:
      if (wparam == HTMAXBUTTON) {
        return 0;
      }
      break;

    case WM_ACTIVATE:
      if (child_content_ != nullptr) {
        SetFocus(child_content_);
      }
      return 0;

    case WM_DWMCOLORIZATIONCOLORCHANGED:
      if (dark_frame_ < 0) {
        UpdateTheme(hwnd);
      }
      return 0;
  }

  return DefWindowProc(window_handle_, message, wparam, lparam);
}

void Win32Window::Destroy() {
  OnDestroy();

  if (window_handle_) {
    DestroyWindow(window_handle_);
    window_handle_ = nullptr;
  }
  if (g_active_window_count == 0) {
    WindowClassRegistrar::GetInstance()->UnregisterWindowClass();
  }
}

Win32Window* Win32Window::GetThisFromHandle(HWND const window) noexcept {
  return reinterpret_cast<Win32Window*>(
      GetWindowLongPtr(window, GWLP_USERDATA));
}

void Win32Window::SetChildContent(HWND content) {
  child_content_ = content;
  SetParent(content, window_handle_);
  SetWindowSubclass(content, ContentProc, 1, reinterpret_cast<DWORD_PTR>(this));
  RECT frame = GetClientArea();

  MoveWindow(content, frame.left, frame.top, frame.right - frame.left,
             frame.bottom - frame.top, true);

  SetFocus(child_content_);
}

RECT Win32Window::GetClientArea() {
  RECT frame;
  GetClientRect(window_handle_, &frame);
  frame.top += TopBorder();
  return frame;
}

// static
bool Win32Window::IsWindows11() {
  static const bool result = [] {
    // GetVersionEx answers by the manifest; RtlGetVersion tells the truth.
    using RtlGetVersion = LONG(WINAPI*)(OSVERSIONINFOW*);
    HMODULE ntdll = GetModuleHandleW(L"ntdll.dll");
    auto get = ntdll ? reinterpret_cast<RtlGetVersion>(
                           GetProcAddress(ntdll, "RtlGetVersion"))
                     : nullptr;
    OSVERSIONINFOW info{sizeof(info)};
    return get != nullptr && get(&info) == 0 && info.dwMajorVersion >= 10 &&
           info.dwBuildNumber >= 22000;
  }();
  return result;
}

int Win32Window::ResizeBorder() const {
  UINT dpi = GetDpiForWindow(window_handle_);
  return GetSystemMetricsForDpi(SM_CYSIZEFRAME, dpi) +
         GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
}

int Win32Window::TopBorder() const {
  return window_handle_ != nullptr && !IsWindows11() &&
                 !IsZoomed(window_handle_)
             ? 1
             : 0;
}

void Win32Window::UpdateFrame() {
  if (window_handle_ == nullptr || IsWindows11()) {
    return;
  }
  // DWM draws a caption's worth of frame under the client area; only the
  // transparent top row (WM_PAINT) shows it, the hosted content covers the
  // rest.
  MARGINS margins{};
  if (TopBorder() > 0) {
    RECT frame{};
    AdjustWindowRectExForDpi(
        &frame, static_cast<DWORD>(GetWindowLongPtr(window_handle_, GWL_STYLE)),
        FALSE, 0, GetDpiForWindow(window_handle_));
    margins.cyTopHeight = -frame.top;
  }
  DwmExtendFrameIntoClientArea(window_handle_, &margins);
}

LRESULT Win32Window::HitTest(POINT screen) const {
  POINT point = screen;
  ScreenToClient(window_handle_, &point);
  RECT client;
  GetClientRect(window_handle_, &client);
  if (!IsZoomed(window_handle_)) {
    const int border = ResizeBorder();
    if (point.y < client.top + border) {
      if (point.x < client.left + border * 2) {
        return HTTOPLEFT;
      }
      if (point.x >= client.right - border * 2) {
        return HTTOPRIGHT;
      }
      return HTTOP;
    }
  }
  if (IsWindows11()) {
    RECT button = maximize_button_;
    OffsetRect(&button, 0, TopBorder());
    if (PtInRect(&button, point)) {
      return HTMAXBUTTON;
    }
  }
  return HTCLIENT;
}

// static
LRESULT CALLBACK Win32Window::ContentProc(HWND window, UINT message,
                                          WPARAM wparam, LPARAM lparam,
                                          UINT_PTR id,
                                          DWORD_PTR data) noexcept {
  if (message == WM_NCHITTEST) {
    auto that = reinterpret_cast<Win32Window*>(data);
    if (that->window_handle_ != nullptr &&
        that->HitTest({GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)}) !=
            HTCLIENT) {
      return HTTRANSPARENT;
    }
  } else if (message == WM_NCDESTROY) {
    RemoveWindowSubclass(window, ContentProc, id);
  }
  return DefSubclassProc(window, message, wparam, lparam);
}

void Win32Window::SetMaximizeState(int state) {
  if (state == maximize_state_) {
    return;
  }
  maximize_state_ = state;
  OnMaximizeButton(state);
}

void Win32Window::SetMaximizeButton(const RECT& rect) {
  maximize_button_ = rect;
}

void Win32Window::ShowSystemMenu(POINT screen) {
  HWND hwnd = window_handle_;
  HMENU menu = GetSystemMenu(hwnd, FALSE);
  if (menu == nullptr) {
    return;
  }
  // The states the system sets before its own window menu.
  const bool zoomed = IsZoomed(hwnd);
  auto enable = [&](UINT command, bool on) {
    EnableMenuItem(menu, command, MF_BYCOMMAND | (on ? MF_ENABLED : MF_GRAYED));
  };
  enable(SC_RESTORE, zoomed);
  enable(SC_MOVE, !zoomed);
  enable(SC_SIZE, !zoomed);
  enable(SC_MINIMIZE, true);
  enable(SC_MAXIMIZE, !zoomed);
  enable(SC_CLOSE, true);
  SetMenuDefaultItem(menu, SC_CLOSE, FALSE);
  const UINT align =
      GetSystemMetrics(SM_MENUDROPALIGNMENT) ? TPM_RIGHTALIGN : TPM_LEFTALIGN;
  const int command = TrackPopupMenu(
      menu, TPM_RETURNCMD | TPM_RIGHTBUTTON | align, screen.x, screen.y, 0,
      hwnd, nullptr);
  if (command != 0) {
    PostMessage(hwnd, WM_SYSCOMMAND, command, 0);
  }
}

void Win32Window::SetDarkFrame(bool dark) {
  dark_frame_ = dark ? 1 : 0;
  BOOL value = dark ? TRUE : FALSE;
  DwmSetWindowAttribute(window_handle_, DWMWA_USE_IMMERSIVE_DARK_MODE, &value,
                        sizeof(value));
}

HWND Win32Window::GetHandle() {
  return window_handle_;
}

void Win32Window::SetQuitOnClose(bool quit_on_close) {
  quit_on_close_ = quit_on_close;
}

bool Win32Window::OnCreate() {
  // No-op; provided for subclasses.
  return true;
}

void Win32Window::OnDestroy() {
  // No-op; provided for subclasses.
}

void Win32Window::UpdateTheme(HWND const window) {
  DWORD light_mode;
  DWORD light_mode_size = sizeof(light_mode);
  LSTATUS result = RegGetValue(HKEY_CURRENT_USER, kGetPreferredBrightnessRegKey,
                               kGetPreferredBrightnessRegValue,
                               RRF_RT_REG_DWORD, nullptr, &light_mode,
                               &light_mode_size);

  if (result == ERROR_SUCCESS) {
    BOOL enable_dark_mode = light_mode == 0;
    DwmSetWindowAttribute(window, DWMWA_USE_IMMERSIVE_DARK_MODE,
                          &enable_dark_mode, sizeof(enable_dark_mode));
  }
}
