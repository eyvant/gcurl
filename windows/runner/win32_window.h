#ifndef RUNNER_WIN32_WINDOW_H_
#define RUNNER_WIN32_WINDOW_H_

#include <windows.h>

#include <functional>
#include <memory>
#include <string>

// A class abstraction for a high DPI-aware Win32 Window. Intended to be
// inherited from by classes that wish to specialize with custom
// rendering and input handling
class Win32Window {
 public:
  struct Point {
    unsigned int x;
    unsigned int y;
    Point(unsigned int x, unsigned int y) : x(x), y(y) {}
  };

  struct Size {
    unsigned int width;
    unsigned int height;
    Size(unsigned int width, unsigned int height)
        : width(width), height(height) {}
  };

  Win32Window();
  virtual ~Win32Window();

  // Creates a win32 window with |title| that is positioned and sized using
  // |origin| and |size|. New windows are created on the default monitor. Window
  // sizes are specified to the OS in physical pixels, hence to ensure a
  // consistent size this function will scale the inputted width and height as
  // as appropriate for the default monitor. The window is invisible until
  // |Show| is called. Returns true if the window was created successfully.
  bool Create(const std::wstring& title, const Point& origin, const Size& size);

  // Show the current window. Returns true if the window was successfully shown.
  bool Show();

  // Release OS resources associated with window.
  void Destroy();

  // Inserts |content| into the window tree.
  void SetChildContent(HWND content);

  // Returns the backing Window handle to enable clients to set icon and other
  // window properties. Returns nullptr if the window has been destroyed.
  HWND GetHandle();

  // If true, closing this window will quit the application.
  void SetQuitOnClose(bool quit_on_close);

  // Return a RECT representing the bounds of the current client area: where the
  // hosted content goes (below the drawn top border on Windows 10).
  RECT GetClientArea();

  // gcurl draws its own title bar (window_chrome.dart). The window keeps its
  // frame on the left, right and bottom (resizing, the shadow, the Windows 11
  // border and corners); the caption is gone and the top edge resizes from
  // inside the client area.

  // Where the maximize button is, in the hosted content's physical pixels;
  // empty for none. On Windows 11 it is the system's maximize button there
  // (HTMAXBUTTON), so hovering it offers Snap layouts.
  void SetMaximizeButton(const RECT& rect);

  // The window menu (restore, move, size, minimize, maximize, close) at a
  // screen point, as a right click on a caption shows it.
  void ShowSystemMenu(POINT screen);

  // Dark or light DWM frame (border, shadow tint) to match gcurl's appearance
  // rather than the system's.
  void SetDarkFrame(bool dark);

  // Windows 11 (build 22000) or later: Snap layouts, a border DWM draws.
  static bool IsWindows11();

 protected:
  // The maximize button's look while the system tracks it (Windows 11): 0
  // normal, 1 hovered, 2 pressed.
  virtual void OnMaximizeButton(int state) {}

  // Processes and route salient window messages for mouse handling,
  // size change and DPI. Delegates handling of these to member overloads that
  // inheriting classes can handle.
  virtual LRESULT MessageHandler(HWND window,
                                 UINT const message,
                                 WPARAM const wparam,
                                 LPARAM const lparam) noexcept;

  // Called when CreateAndShow is called, allowing subclass window-related
  // setup. Subclasses should return false if setup fails.
  virtual bool OnCreate();

  // Called when Destroy is called.
  virtual void OnDestroy();

 private:
  friend class WindowClassRegistrar;

  // OS callback called by message pump. Handles the WM_NCCREATE message which
  // is passed when the non-client area is being created and enables automatic
  // non-client DPI scaling so that the non-client area automatically
  // responds to changes in DPI. All other messages are handled by
  // MessageHandler.
  static LRESULT CALLBACK WndProc(HWND const window,
                                  UINT const message,
                                  WPARAM const wparam,
                                  LPARAM const lparam) noexcept;

  // Retrieves a class instance pointer for |window|
  static Win32Window* GetThisFromHandle(HWND const window) noexcept;

  // Update the window frame's theme to match the system theme.
  static void UpdateTheme(HWND const window);

  // The resize band: frame thickness plus padding at the window's DPI.
  int ResizeBorder() const;

  // Rows at the top of the client area left to DWM to draw the frame's top
  // edge (Windows 10, not maximized): 1, else 0.
  int TopBorder() const;

  // Extends the DWM frame under the client area's top edge (Windows 10).
  void UpdateFrame();

  // HTTOP and its corners in the top resize band, HTMAXBUTTON on the maximize
  // button (Windows 11), else HTCLIENT.
  LRESULT HitTest(POINT screen) const;

  void SetMaximizeState(int state);

  // The hosted content lets the hits above through to this window.
  static LRESULT CALLBACK ContentProc(HWND window, UINT message, WPARAM wparam,
                                      LPARAM lparam, UINT_PTR id,
                                      DWORD_PTR data) noexcept;

  // In the hosted content's coordinates.
  RECT maximize_button_{};
  int maximize_state_ = 0;
  bool maximize_pressed_ = false;
  bool tracking_nonclient_ = false;

  // -1: follow the system theme.
  int dark_frame_ = -1;

  bool quit_on_close_ = false;

  // window handle for top level window.
  HWND window_handle_ = nullptr;

  // window handle for hosted content.
  HWND child_content_ = nullptr;
};

#endif  // RUNNER_WIN32_WINDOW_H_
