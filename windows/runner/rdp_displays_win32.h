#ifndef RUNNER_RDP_DISPLAYS_WIN32_H_
#define RUNNER_RDP_DISPLAYS_WIN32_H_

#include <utility>

#include "screen_displays_win32.h"
#include "screen_session_win32.h"

namespace screen_displays {

struct RdpDisplay {
  std::wstring source;
  std::wstring target;
  RECT bounds;
  HMONITOR monitor;
};

inline BOOL CALLBACK CollectRdpDisplay(HMONITOR monitor, HDC, LPRECT,
                                       LPARAM context) {
  auto& displays = *reinterpret_cast<std::vector<RdpDisplay>*>(context);
  MONITORINFOEXW info{};
  info.cbSize = sizeof(info);
  if (!::GetMonitorInfoW(monitor, &info) || !info.szDevice[0] ||
      ::IsRectEmpty(&info.rcMonitor)) {
    return FALSE;
  }
  const auto& rect = info.rcMonitor;
  // This ID is ephemeral and used only within the current Windows session.
  // Include geometry to reject a changed bounds before the helper opens.
  std::wstring target = L"rdp:" + std::to_wstring(reinterpret_cast<UINT_PTR>(monitor));
  for (const LONG edge : {rect.left, rect.top, rect.right, rect.bottom}) {
    target += L":" + std::to_wstring(edge);
  }
  displays.push_back({info.szDevice, std::move(target), rect, monitor});
  return TRUE;
}

inline std::vector<RdpDisplay> ReadRdpDisplays() {
  if (!::GetSystemMetrics(SM_REMOTESESSION) || !IsSharingDesktopActive()) return {};
  // The capture helper and the Flutter runner may have different default
  // thread DPI contexts. Enumerate and crop in physical desktop coordinates.
  const auto previous = ::SetThreadDpiAwarenessContext(
      DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
  if (!previous) return {};
  std::vector<RdpDisplay> displays;
  const auto ok = ::EnumDisplayMonitors(nullptr, nullptr, CollectRdpDisplay,
                                       reinterpret_cast<LPARAM>(&displays));
  ::SetThreadDpiAwarenessContext(previous);
  if (!ok || !IsSharingDesktopActive()) return {};

  std::vector<RdpDisplay> unique;
  for (const auto& display : displays) {
    const auto matches = std::count_if(displays.begin(), displays.end(),
        [&](const auto& other) {
          RECT overlap{};
          return SameName(display.source, other.source) ||
                 ::IntersectRect(&overlap, &display.bounds, &other.bounds);
        });
    if (matches == 1) unique.push_back(display);
  }
  return unique;
}

inline std::optional<RECT> ReadRdpBounds(const std::wstring& source,
                                         const std::wstring& target) {
  const auto displays = ReadRdpDisplays();
  const auto match = std::find_if(displays.begin(), displays.end(),
      [&](const auto& display) {
        return SameName(display.source, source) && display.target == target;
      });
  if (match == displays.end()) return std::nullopt;
  return match->bounds;
}

}  // namespace screen_displays

#endif  // RUNNER_RDP_DISPLAYS_WIN32_H_
