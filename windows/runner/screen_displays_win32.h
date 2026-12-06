#ifndef RUNNER_SCREEN_DISPLAYS_WIN32_H_
#define RUNNER_SCREEN_DISPLAYS_WIN32_H_

#include <windows.h>
#include <dbt.h>

#include <algorithm>
#include <optional>
#include <string>
#include <vector>

namespace screen_displays {

// GUID_DEVINTERFACE_MONITOR from ntddvdeo.h; not exported by uuid.lib.
inline constexpr GUID kMonitorInterface = {
    0xe6f07b5f, 0xee97, 0x4a90, {0xb0, 0x76, 0x33, 0xf5, 0x7b, 0xf4, 0xea, 0xa7}};

struct DisplayPath {
  std::wstring source;
  std::wstring target;
  std::wstring name;
  DISPLAYCONFIG_PATH_INFO path;
};

inline bool SameName(const std::wstring& a, const std::wstring& b) {
  return ::CompareStringOrdinal(a.c_str(), -1, b.c_str(), -1, TRUE) == CSTR_EQUAL;
}

inline bool SameAdapter(LUID a, LUID b) {
  return a.HighPart == b.HighPart && a.LowPart == b.LowPart;
}

inline bool SamePath(const DisplayPath& a, const DisplayPath& b) {
  const auto& x = a.path;
  const auto& y = b.path;
  return SameName(a.source, b.source) && SameName(a.target, b.target) &&
         SameAdapter(x.sourceInfo.adapterId, y.sourceInfo.adapterId) &&
         x.sourceInfo.id == y.sourceInfo.id &&
         SameAdapter(x.targetInfo.adapterId, y.targetInfo.adapterId) &&
         x.targetInfo.id == y.targetInfo.id && x.flags == y.flags &&
         x.sourceInfo.statusFlags == y.sourceInfo.statusFlags &&
         x.targetInfo.statusFlags == y.targetInfo.statusFlags &&
         x.targetInfo.targetAvailable == y.targetInfo.targetAvailable &&
         x.targetInfo.outputTechnology == y.targetInfo.outputTechnology &&
         x.targetInfo.rotation == y.targetInfo.rotation;
}

inline bool SameTopology(const std::vector<DisplayPath>& a,
                         const std::vector<DisplayPath>& b) {
  return std::is_permutation(a.begin(), a.end(), b.begin(), b.end(), SamePath);
}

inline const DisplayPath* UniquePath(const std::vector<DisplayPath>& paths,
                                     const std::wstring& source,
                                     const std::wstring& target) {
  if (source.empty() || target.empty()) return nullptr;
  const DisplayPath* pair = nullptr;
  size_t source_count = 0, target_count = 0;
  for (const auto& path : paths) {
    const bool same_source = SameName(path.source, source);
    const bool same_target = SameName(path.target, target);
    source_count += same_source;
    target_count += same_target;
    if (same_source && same_target) pair = &path;
  }
  return source_count == 1 && target_count == 1 ? pair : nullptr;
}

inline std::optional<std::vector<DisplayPath>> ReadActivePaths() {
  constexpr UINT32 flags = QDC_ONLY_ACTIVE_PATHS;
  for (int attempt = 0; attempt < 3; ++attempt) {
    UINT32 path_count = 0, mode_count = 0;
    if (::GetDisplayConfigBufferSizes(flags, &path_count, &mode_count) !=
        ERROR_SUCCESS) {
      return std::nullopt;
    }
    if (path_count == 0) return std::vector<DisplayPath>();
    std::vector<DISPLAYCONFIG_PATH_INFO> paths(path_count);
    std::vector<DISPLAYCONFIG_MODE_INFO> modes(mode_count == 0 ? 1 : mode_count);
    const LONG result = ::QueryDisplayConfig(flags, &path_count, paths.data(),
                                             &mode_count, modes.data(), nullptr);
    if (result == ERROR_INSUFFICIENT_BUFFER) continue;
    if (result != ERROR_SUCCESS) return std::nullopt;

    std::vector<DisplayPath> displays;
    for (UINT32 i = 0; i < path_count; ++i) {
      const auto& path = paths[i];
      DISPLAYCONFIG_SOURCE_DEVICE_NAME source = {};
      source.header.type = DISPLAYCONFIG_DEVICE_INFO_GET_SOURCE_NAME;
      source.header.size = sizeof(source);
      source.header.adapterId = path.sourceInfo.adapterId;
      source.header.id = path.sourceInfo.id;
      if (::DisplayConfigGetDeviceInfo(&source.header) != ERROR_SUCCESS ||
          !source.viewGdiDeviceName[0]) {
        return std::nullopt;
      }
      DISPLAYCONFIG_TARGET_DEVICE_NAME target = {};
      if (path.targetInfo.targetAvailable) {
        target.header.type = DISPLAYCONFIG_DEVICE_INFO_GET_TARGET_NAME;
        target.header.size = sizeof(target);
        target.header.adapterId = path.targetInfo.adapterId;
        target.header.id = path.targetInfo.id;
        if (::DisplayConfigGetDeviceInfo(&target.header) != ERROR_SUCCESS) {
          return std::nullopt;
        }
      }
      // Include paths without a target identity: they can still make a source
      // ambiguous when another target is cloned onto it.
      displays.push_back({source.viewGdiDeviceName, target.monitorDevicePath,
                          target.monitorFriendlyDeviceName, path});
    }
    return displays;
  }
  return std::nullopt;
}

inline HDEVNOTIFY RegisterMonitorNotifications(HWND window) {
  DEV_BROADCAST_DEVICEINTERFACE_W filter = {};
  filter.dbcc_size = sizeof(filter);
  filter.dbcc_devicetype = DBT_DEVTYP_DEVICEINTERFACE;
  filter.dbcc_classguid = kMonitorInterface;
  return ::RegisterDeviceNotificationW(window, &filter,
                                       DEVICE_NOTIFY_WINDOW_HANDLE);
}

inline bool IsTopologyChange(UINT message, WPARAM event, LPARAM data) {
  if (message == WM_DISPLAYCHANGE) return true;
  if (message != WM_DEVICECHANGE || !data ||
      (event != DBT_DEVICEARRIVAL && event != DBT_DEVICEREMOVEPENDING &&
       event != DBT_DEVICEREMOVECOMPLETE)) {
    return false;
  }
  const auto* header = reinterpret_cast<const DEV_BROADCAST_HDR*>(data);
  if (header->dbch_devicetype != DBT_DEVTYP_DEVICEINTERFACE ||
      header->dbch_size < sizeof(DEV_BROADCAST_DEVICEINTERFACE_W)) {
    return false;
  }
  const auto* device =
      reinterpret_cast<const DEV_BROADCAST_DEVICEINTERFACE_W*>(data);
  return ::IsEqualGUID(device->dbcc_classguid, kMonitorInterface);
}

}  // namespace screen_displays

#endif  // RUNNER_SCREEN_DISPLAYS_WIN32_H_
