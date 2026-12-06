#ifndef RUNNER_SCREEN_MODES_WIN32_H_
#define RUNNER_SCREEN_MODES_WIN32_H_

#include "screen_displays_win32.h"

#include <algorithm>
#include <cstdint>
#include <map>
#include <utility>

namespace screen_displays {

struct DisplayMode {
  DWORD width;
  DWORD height;
  DWORD refresh_hz;
  bool current;
};

inline bool HasModeTarget(const std::wstring& source,
                          const std::wstring& target) {
  const auto paths = ReadActivePaths();
  return paths && UniquePath(*paths, source, target);
}

inline std::optional<DEVMODEW> ReadCurrentMode(const std::wstring& source) {
  DEVMODEW mode{};
  mode.dmSize = sizeof(mode);
  if (!::EnumDisplaySettingsW(source.c_str(), ENUM_CURRENT_SETTINGS, &mode) ||
      !mode.dmPelsWidth || !mode.dmPelsHeight) {
    return std::nullopt;
  }
  return mode;
}

// Share the same driver enumeration and width/height choice for listing and
// applying. No caller can choose a refresh rate or supply a raw DEVMODE.
inline std::map<std::pair<DWORD, DWORD>, DEVMODEW> ReadSelectableModes(
    const std::wstring& source, const DEVMODEW& current) {
  std::map<std::pair<DWORD, DWORD>, DEVMODEW> modes;
  for (DWORD index = 0;; ++index) {
    DEVMODEW mode{};
    mode.dmSize = sizeof(mode);
    if (!::EnumDisplaySettingsW(source.c_str(), index, &mode)) break;
    if (mode.dmPelsWidth < 640 || mode.dmPelsHeight < 480 ||
        mode.dmBitsPerPel != current.dmBitsPerPel ||
        ((mode.dmFields & DM_DISPLAYORIENTATION) &&
         mode.dmDisplayOrientation != current.dmDisplayOrientation)) {
      continue;
    }
    auto [it, inserted] = modes.try_emplace(
        std::make_pair(mode.dmPelsWidth, mode.dmPelsHeight), mode);
    if (!inserted && mode.dmDisplayFrequency > it->second.dmDisplayFrequency) {
      it->second = mode;
    }
  }
  return modes;
}

inline std::vector<DisplayMode> ReadDisplayModes(const std::wstring& source,
                                                 const std::wstring& target) {
  if (::GetSystemMetrics(SM_REMOTESESSION) || !HasModeTarget(source, target)) {
    return {};
  }
  const auto current = ReadCurrentMode(source);
  if (!current) return {};
  const auto active = std::make_pair(current->dmPelsWidth, current->dmPelsHeight);
  auto selectable = ReadSelectableModes(source, *current);
  if (!HasModeTarget(source, target)) return {};
  selectable[active] = *current;
  std::vector<DisplayMode> modes;
  for (const auto& [size, mode] : selectable) {
    const auto rate = mode.dmDisplayFrequency;
    modes.push_back({size.first, size.second, rate > 1 ? rate : 0,
                     size == active});
  }
  std::sort(modes.begin(), modes.end(), [](const auto& a, const auto& b) {
    const auto a_area = static_cast<uint64_t>(a.width) * a.height;
    const auto b_area = static_cast<uint64_t>(b.width) * b.height;
    return a_area != b_area ? a_area > b_area : a.width > b.width;
  });
  return modes;
}

}  // namespace screen_displays

#endif  // RUNNER_SCREEN_MODES_WIN32_H_
