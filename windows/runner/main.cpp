#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter_windows.h>
#include <windows.h>

#include <cstdlib>
#include <memory>
#include <string>

#include "flutter/generated_plugin_registrant.h"

namespace {
constexpr wchar_t kWindowClass[] = L"AmitarSlidesFlutterWindow";
constexpr wchar_t kWindowTitle[] = L"AmitarSlides";
constexpr int kInitialWidth = 1440;
constexpr int kInitialHeight = 900;
std::unique_ptr<flutter::FlutterViewController> g_controller;
HWND g_flutterView = nullptr;

void ResizeFlutterView(HWND window) {
  if (g_flutterView == nullptr) return;
  RECT client{};
  if (!GetClientRect(window, &client)) return;
  SetWindowPos(g_flutterView, nullptr, 0, 0, client.right - client.left,
               client.bottom - client.top, SWP_NOZORDER | SWP_NOACTIVATE);
}

LRESULT CALLBACK WindowProc(HWND window, UINT message, WPARAM wparam, LPARAM lparam) {
  switch (message) {
    case WM_SIZE:
      ResizeFlutterView(window);
      return 0;
    case WM_ERASEBKGND:
      return 1;
    case WM_DESTROY:
      g_flutterView = nullptr;
      g_controller.reset();
      PostQuitMessage(0);
      return 0;
    default:
      return DefWindowProcW(window, message, wparam, lparam);
  }
}
}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE,
                      _In_ wchar_t*, _In_ int show_command) {
  if (FAILED(CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED))) {
    return EXIT_FAILURE;
  }

  WNDCLASSW window_class{};
  window_class.hInstance = instance;
  window_class.lpszClassName = kWindowClass;
  window_class.lpfnWndProc = WindowProc;
  window_class.hCursor = LoadCursor(nullptr, IDC_ARROW);
  window_class.hIcon = LoadIcon(instance, MAKEINTRESOURCE(101));
  window_class.hbrBackground = reinterpret_cast<HBRUSH>(COLOR_WINDOW + 1);
  if (!RegisterClassW(&window_class) && GetLastError() != ERROR_CLASS_ALREADY_EXISTS) {
    CoUninitialize();
    return EXIT_FAILURE;
  }

  RECT desired{0, 0, kInitialWidth, kInitialHeight};
  AdjustWindowRect(&desired, WS_OVERLAPPEDWINDOW, FALSE);
  HWND window = CreateWindowExW(0, kWindowClass, kWindowTitle,
      WS_OVERLAPPEDWINDOW, CW_USEDEFAULT, CW_USEDEFAULT,
      desired.right - desired.left, desired.bottom - desired.top,
      nullptr, nullptr, instance, nullptr);
  if (window == nullptr) {
    CoUninitialize();
    return EXIT_FAILURE;
  }

  RECT client{};
  GetClientRect(window, &client);
  flutter::DartProject project(L"data");
  g_controller = std::make_unique<flutter::FlutterViewController>(
      client.right - client.left, client.bottom - client.top, project);
  if (!g_controller->engine() || !g_controller->view()) {
    g_controller.reset();
    DestroyWindow(window);
    CoUninitialize();
    return EXIT_FAILURE;
  }

  RegisterPlugins(g_controller->engine());
  g_flutterView = g_controller->view()->GetNativeWindow();
  SetParent(g_flutterView, window);
  SetWindowLongPtrW(g_flutterView, GWL_STYLE,
      WS_CHILD | WS_VISIBLE | WS_CLIPSIBLINGS | WS_CLIPCHILDREN);
  ResizeFlutterView(window);

  ShowWindow(window, show_command);
  UpdateWindow(window);
  g_controller->ForceRedraw();

  MSG message{};
  while (GetMessageW(&message, nullptr, 0, 0) > 0) {
    TranslateMessage(&message);
    DispatchMessageW(&message);
  }
  g_controller.reset();
  CoUninitialize();
  return static_cast<int>(message.wParam);
}
