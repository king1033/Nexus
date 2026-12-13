#include "screen_control_win32.h"

#include <algorithm>
#include <cmath>
#include <cstring>
#include <limits>
#include <utility>

#include "rdp_displays_win32.h"
#include "screen_modes_win32.h"
#include "screen_session_win32.h"

namespace screen_control {
namespace {

constexpr uint8_t kInputPacket = 0x10;
constexpr uint8_t kAbsolute = 1;
constexpr uint8_t kRelative = 2;
constexpr uint8_t kButton = 3;
constexpr uint8_t kScroll = 4;
constexpr uint8_t kKey = 5;
constexpr uint8_t kText = 6;
constexpr uint8_t kShortcut = 7;
constexpr size_t kMaxTextBytes = 4096;  // Matches the link's 4100-byte packet cap.
constexpr ULONG_PTR kInputTag = 0x4E585343;  // NXSC
constexpr ULONGLONG kYieldMs = 3000;
constexpr ULONGLONG kMoveWindowMs = 300;
constexpr int64_t kMoveThresholdPx = 20;
constexpr UINT kPollMs = 40;
constexpr float kMaxScroll = 32.0f;  // Wheel notches per packet.

struct Key {
  WORD vk;
  bool extended;
};

constexpr WORD kModifierKeys[][2] = {{VK_LCONTROL, VK_RCONTROL},
                                     {VK_LSHIFT, VK_RSHIFT},
                                     {VK_LMENU, VK_RMENU},
                                     {VK_LWIN, VK_RWIN}};
constexpr uint32_t kLeftModifierHid = 0xE0;
// BaoCode IDs 1–6 are Ctrl+C/V/X/Z/Y/A, followed by navigation and edit keys.
constexpr uint32_t kShortcutKeys[] = {0x06, 0x19, 0x1B, 0x1D, 0x1C, 0x04,
                                      0x29, 0x2B, 0x28, 0x2A, 0x4C,
                                      0x52, 0x51, 0x50, 0x4F};

// USB HID keyboard-page usage IDs, following BaoCode's Windows mapping.
Key MapKey(uint32_t hid) {
  if (hid >= 0x04 && hid <= 0x1D) return {static_cast<WORD>('A' + hid - 4), false};
  if (hid >= 0x1E && hid <= 0x26) return {static_cast<WORD>('1' + hid - 0x1E), false};
  if (hid == 0x27) return {'0', false};
  if (hid >= 0x3A && hid <= 0x45) return {static_cast<WORD>(VK_F1 + hid - 0x3A), false};
  if (hid >= 0x68 && hid <= 0x73) return {static_cast<WORD>(VK_F13 + hid - 0x68), false};
  if (hid >= 0x59 && hid <= 0x61) return {static_cast<WORD>(VK_NUMPAD1 + hid - 0x59), false};
  switch (hid) {
    case 0x28: return {VK_RETURN, false};
    case 0x29: return {VK_ESCAPE, false};
    case 0x2A: return {VK_BACK, false};
    case 0x2B: return {VK_TAB, false};
    case 0x2C: return {VK_SPACE, false};
    case 0x2D: return {VK_OEM_MINUS, false};
    case 0x2E: return {VK_OEM_PLUS, false};
    case 0x2F: return {VK_OEM_4, false};
    case 0x30: return {VK_OEM_6, false};
    case 0x31:
    case 0x32: return {VK_OEM_5, false};
    case 0x33: return {VK_OEM_1, false};
    case 0x34: return {VK_OEM_7, false};
    case 0x35: return {VK_OEM_3, false};
    case 0x36: return {VK_OEM_COMMA, false};
    case 0x37: return {VK_OEM_PERIOD, false};
    case 0x38: return {VK_OEM_2, false};
    case 0x39: return {VK_CAPITAL, false};
    case 0x46: return {VK_SNAPSHOT, true};
    case 0x47: return {VK_SCROLL, false};
    case 0x48: return {VK_PAUSE, false};
    case 0x49: return {VK_INSERT, true};
    case 0x4A: return {VK_HOME, true};
    case 0x4B: return {VK_PRIOR, true};
    case 0x4C: return {VK_DELETE, true};
    case 0x4D: return {VK_END, true};
    case 0x4E: return {VK_NEXT, true};
    case 0x4F: return {VK_RIGHT, true};
    case 0x50: return {VK_LEFT, true};
    case 0x51: return {VK_DOWN, true};
    case 0x52: return {VK_UP, true};
    case 0x53: return {VK_NUMLOCK, true};
    case 0x54: return {VK_DIVIDE, true};
    case 0x55: return {VK_MULTIPLY, false};
    case 0x56: return {VK_SUBTRACT, false};
    case 0x57: return {VK_ADD, false};
    case 0x58: return {VK_RETURN, true};
    case 0x62: return {VK_NUMPAD0, false};
    case 0x63: return {VK_DECIMAL, false};
    case 0x64: return {VK_OEM_102, false};
    case 0x65: return {VK_APPS, true};
    case 0xE0: return {VK_LCONTROL, false};
    case 0xE1: return {VK_LSHIFT, false};
    case 0xE2: return {VK_LMENU, false};
    case 0xE3: return {VK_LWIN, true};
    case 0xE4: return {VK_RCONTROL, true};
    case 0xE5: return {VK_RSHIFT, false};
    case 0xE6: return {VK_RMENU, true};
    case 0xE7: return {VK_RWIN, true};
    default: return {0, false};
  }
}

struct Button {
  int vk;
  DWORD down;
  DWORD up;
};

constexpr Button kButtons[] = {
    {VK_LBUTTON, MOUSEEVENTF_LEFTDOWN, MOUSEEVENTF_LEFTUP},
    {VK_RBUTTON, MOUSEEVENTF_RIGHTDOWN, MOUSEEVENTF_RIGHTUP},
    {VK_MBUTTON, MOUSEEVENTF_MIDDLEDOWN, MOUSEEVENTF_MIDDLEUP},
};

uint32_t ReadU32(const uint8_t* bytes) {
  return uint32_t{bytes[0]} | (uint32_t{bytes[1]} << 8) |
         (uint32_t{bytes[2]} << 16) | (uint32_t{bytes[3]} << 24);
}

float ReadFloat(const uint8_t* bytes) {
  static_assert(sizeof(float) == sizeof(uint32_t));
  const uint32_t bits = ReadU32(bytes);
  float value;
  std::memcpy(&value, &bits, sizeof(value));
  return value;
}

bool Bounded(float value, float low, float high) {
  return std::isfinite(value) && value >= low && value <= high;
}

struct Packet {
  uint8_t kind;
  uint8_t button = 0;
  bool down = false;
  uint32_t hid = 0;
  uint8_t modifiers = 0;
  float x = 0;
  float y = 0;
};

std::optional<Packet> Decode(const std::vector<uint8_t>& bytes,
                             uint16_t display_id) {
  if (bytes.size() < 2 || bytes[0] != kInputPacket) return std::nullopt;
  Packet packet{bytes[1]};
  if (packet.kind == kKey) {
    if (bytes.size() != 8 || bytes[6] > 1 || (bytes[7] & 0xF0) != 0) {
      return std::nullopt;
    }
    packet.hid = ReadU32(bytes.data() + 2);
    packet.down = bytes[6] == 1;
    packet.modifiers = bytes[7];
    return MapKey(packet.hid).vk ? std::optional<Packet>(packet) : std::nullopt;
  }
  if (packet.kind == kText) {
    if (bytes.size() < 4) return std::nullopt;
    const size_t length = size_t{bytes[2]} | (size_t{bytes[3]} << 8);
    if (!length || length > kMaxTextBytes || length != bytes.size() - 4) {
      return std::nullopt;
    }
    return packet;
  }
  if (packet.kind == kShortcut) {
    if (bytes.size() != 3 || bytes[2] < 1 ||
        bytes[2] > std::size(kShortcutKeys)) return std::nullopt;
    return packet;
  }
  if (packet.kind < kAbsolute || packet.kind > kScroll ||
      bytes.size() != (packet.kind == kButton ? 14u : 12u) ||
      (uint32_t{bytes[2]} | (uint32_t{bytes[3]} << 8)) != display_id) {
    return std::nullopt;
  }
  size_t xy = 4;
  if (packet.kind == kButton) {
    if (bytes[4] >= std::size(kButtons) || bytes[5] > 1) return std::nullopt;
    packet.button = bytes[4];
    packet.down = bytes[5] == 1;
    xy = 6;
  }
  packet.x = ReadFloat(bytes.data() + xy);
  packet.y = ReadFloat(bytes.data() + xy + 4);
  if (packet.kind == kButton && packet.x == -1.0f && packet.y == -1.0f) {
    return packet;  // Both coordinates explicitly request the current cursor.
  }
  const float low = packet.kind == kRelative ? -1.0f :
                    packet.kind == kScroll ? -kMaxScroll : 0.0f;
  const float high = packet.kind == kScroll ? kMaxScroll : 1.0f;
  if (!Bounded(packet.x, low, high) || !Bounded(packet.y, low, high)) {
    return std::nullopt;
  }
  return packet;
}

bool OnInputDesktop() {
  return screen_displays::IsSharingDesktopActive();
}

RECT VirtualBounds() {
  const LONG x = ::GetSystemMetrics(SM_XVIRTUALSCREEN);
  const LONG y = ::GetSystemMetrics(SM_YVIRTUALSCREEN);
  return {x, y, x + ::GetSystemMetrics(SM_CXVIRTUALSCREEN),
                y + ::GetSystemMetrics(SM_CYVIRTUALSCREEN)};
}

struct MonitorSearch {
  const std::wstring& source;
  HMONITOR monitor = nullptr;
  RECT bounds{};
  unsigned matches = 0;
};

BOOL CALLBACK FindMonitor(HMONITOR monitor, HDC, LPRECT, LPARAM data) {
  auto& search = *reinterpret_cast<MonitorSearch*>(data);
  MONITORINFOEXW info{};
  info.cbSize = sizeof(info);
  if (!::GetMonitorInfoW(monitor, &info)) return FALSE;
  if (::CompareStringOrdinal(info.szDevice, -1, search.source.c_str(), -1,
                             TRUE) == CSTR_EQUAL) {
    search.monitor = monitor;
    search.bounds = info.rcMonitor;
    ++search.matches;
  }
  return TRUE;
}

constexpr DWORD kModeFields = DM_POSITION | DM_DISPLAYORIENTATION |
    DM_BITSPERPEL | DM_PELSWIDTH | DM_PELSHEIGHT | DM_DISPLAYFLAGS |
    DM_DISPLAYFREQUENCY;
constexpr DWORD kObservedFields = kModeFields | DM_DISPLAYFIXEDOUTPUT;

bool SameMode(const DEVMODEW& a, const DEVMODEW& b) {
  return (a.dmFields & kObservedFields) == (b.dmFields & kObservedFields) &&
         a.dmPelsWidth == b.dmPelsWidth && a.dmPelsHeight == b.dmPelsHeight &&
         a.dmBitsPerPel == b.dmBitsPerPel && a.dmDisplayFlags == b.dmDisplayFlags &&
         a.dmDisplayFrequency == b.dmDisplayFrequency &&
         a.dmPosition.x == b.dmPosition.x && a.dmPosition.y == b.dmPosition.y &&
         a.dmDisplayOrientation == b.dmDisplayOrientation &&
         (!(a.dmFields & DM_DISPLAYFIXEDOUTPUT) ||
          a.dmDisplayFixedOutput == b.dmDisplayFixedOutput);
}

struct Surface {
  std::wstring source;
  HMONITOR handle;
  RECT bounds;
  DWORD flags;
  DEVMODEW mode;
};

struct Layout {
  std::vector<screen_displays::DisplayPath> paths;
  std::vector<Surface> surfaces;
  RECT desktop;
};

std::optional<RECT> ModeBounds(const DEVMODEW& mode) {
  const int64_t right = int64_t{mode.dmPosition.x} + mode.dmPelsWidth;
  const int64_t bottom = int64_t{mode.dmPosition.y} + mode.dmPelsHeight;
  if (right > std::numeric_limits<LONG>::max() ||
      bottom > std::numeric_limits<LONG>::max()) return std::nullopt;
  return RECT{mode.dmPosition.x, mode.dmPosition.y, static_cast<LONG>(right),
              static_cast<LONG>(bottom)};
}

RECT LayoutBounds(const std::vector<Surface>& surfaces) {
  RECT desktop{};
  for (const auto& surface : surfaces) {
    ::UnionRect(&desktop, &desktop, &surface.bounds);
  }
  return desktop;
}

BOOL CALLBACK ReadSurface(HMONITOR monitor, HDC, LPRECT, LPARAM data) {
  auto& surfaces = *reinterpret_cast<std::vector<Surface>*>(data);
  MONITORINFOEXW info{};
  info.cbSize = sizeof(info);
  if (!::GetMonitorInfoW(monitor, &info)) return FALSE;
  const auto mode = screen_displays::ReadCurrentMode(info.szDevice);
  if (!mode || (mode->dmFields & kModeFields) != kModeFields) return FALSE;
  const auto bounds = ModeBounds(*mode);
  if (!bounds || !::EqualRect(&*bounds, &info.rcMonitor) ||
      std::any_of(surfaces.begin(), surfaces.end(), [&](const auto& surface) {
        return screen_displays::SameName(info.szDevice, surface.source);
      })) return FALSE;
  surfaces.push_back({info.szDevice, monitor, info.rcMonitor, info.dwFlags, *mode});
  return TRUE;
}

std::optional<Layout> ReadLayout() {
  auto paths = screen_displays::ReadActivePaths();
  if (!paths || paths->empty()) return std::nullopt;
  Layout layout{std::move(*paths), {}, {}};
  if (!::EnumDisplayMonitors(nullptr, nullptr, ReadSurface,
                             reinterpret_cast<LPARAM>(&layout.surfaces))) {
    return std::nullopt;
  }
  // Do not attest to a partial view (e.g. a driver-only or mirrored surface).
  for (const auto& path : layout.paths) {
    if (std::none_of(layout.surfaces.begin(), layout.surfaces.end(),
                     [&](const auto& surface) {
          return screen_displays::SameName(path.source, surface.source);
        })) return std::nullopt;
  }
  for (const auto& surface : layout.surfaces) {
    if (std::none_of(layout.paths.begin(), layout.paths.end(), [&](const auto& path) {
          return screen_displays::SameName(path.source, surface.source);
        })) return std::nullopt;
  }
  std::sort(layout.surfaces.begin(), layout.surfaces.end(), [](const auto& a, const auto& b) {
    return a.source < b.source;
  });
  layout.desktop = VirtualBounds();
  const RECT extent = LayoutBounds(layout.surfaces);
  if (!::EqualRect(&extent, &layout.desktop)) return std::nullopt;
  return layout;
}

// During apply the selected source's driver may change its HMONITOR, scaling
// and signal timing. After apply, the observed values must also stay stable.
bool SameSignal(const screen_displays::DisplayPath& a,
                const screen_displays::DisplayPath& b) {
  const auto& x = a.path.targetInfo;
  const auto& y = b.path.targetInfo;
  return x.scaling == y.scaling && x.scanLineOrdering == y.scanLineOrdering &&
         x.refreshRate.Numerator == y.refreshRate.Numerator &&
         x.refreshRate.Denominator == y.refreshRate.Denominator;
}

bool SameLayout(const Layout& a, const Layout& b,
                const std::wstring* switching = nullptr) {
  if (a.surfaces.size() != b.surfaces.size() ||
      !::EqualRect(&a.desktop, &b.desktop) ||
      !std::is_permutation(a.paths.begin(), a.paths.end(), b.paths.begin(), b.paths.end(),
                           [&](const auto& x, const auto& y) {
        return screen_displays::SamePath(x, y) &&
               ((switching && screen_displays::SameName(x.source, *switching)) ||
                SameSignal(x, y));
      })) return false;
  return std::equal(a.surfaces.begin(), a.surfaces.end(), b.surfaces.begin(),
                    [&](const auto& x, const auto& y) {
    return x.source == y.source && x.flags == y.flags &&
           ::EqualRect(&x.bounds, &y.bounds) && SameMode(x.mode, y.mode) &&
           (x.handle == y.handle || (switching && screen_displays::SameName(x.source, *switching)));
  });
}

std::optional<size_t> FindSurface(const Layout& layout, const std::wstring& source) {
  for (size_t i = 0; i < layout.surfaces.size(); ++i) {
    if (screen_displays::SameName(layout.surfaces[i].source, source)) return i;
  }
  return std::nullopt;
}

bool ProjectMode(Layout& layout, size_t index, const DEVMODEW& mode) {
  auto& surface = layout.surfaces[index];
  const auto bounds = ModeBounds(mode);
  if (!bounds) return false;
  surface.mode = mode;
  surface.bounds = *bounds;
  layout.desktop = LayoutBounds(layout.surfaces);
  if (int64_t{layout.desktop.right} - layout.desktop.left > 65536 ||
      int64_t{layout.desktop.bottom} - layout.desktop.top > 65536) return false;

  // Avoid asking Windows to relocate other displays: no overlap, and each
  // display must remain connected to the desktop by a shared edge.
  const size_t count = layout.surfaces.size();
  std::vector<bool> reached(count, false);
  reached[index] = true;
  for (size_t pass = 0; pass < count; ++pass) {
    for (size_t i = 0; i < count; ++i) {
      if (!reached[i]) continue;
      const auto& a = layout.surfaces[i].bounds;
      for (size_t j = 0; j < count; ++j) {
        if (i == j) continue;
        const auto& b = layout.surfaces[j].bounds;
        const LONG horizontal = std::min(a.right, b.right) - std::max(a.left, b.left);
        const LONG vertical = std::min(a.bottom, b.bottom) - std::max(a.top, b.top);
        if (horizontal > 0 && vertical > 0) return false;
        if ((horizontal > 0 && vertical == 0) || (horizontal == 0 && vertical > 0)) {
          reached[j] = true;
        }
      }
    }
  }
  return std::all_of(reached.begin(), reached.end(), [](bool value) { return value; });
}

bool MatchesDisplayChange(const DEVMODEW& mode, WPARAM bits, LPARAM dimensions) {
  return bits == mode.dmBitsPerPel && LOWORD(dimensions) == mode.dmPelsWidth &&
         HIWORD(dimensions) == mode.dmPelsHeight;
}

LONG ChangeMode(const std::wstring& source, DEVMODEW mode, DWORD flags) {
  mode.dmSize = sizeof(mode);
  mode.dmDriverExtra = 0;
  mode.dmFields &= kObservedFields;
  return ::ChangeDisplaySettingsExW(source.c_str(), &mode, nullptr, flags, nullptr);
}

INPUT MouseEvent(DWORD flags) {
  INPUT input{};
  input.type = INPUT_MOUSE;
  input.mi.dwFlags = flags;
  input.mi.dwExtraInfo = kInputTag;
  return input;
}

INPUT KeyEvent(Key key, bool down) {
  INPUT input{};
  input.type = INPUT_KEYBOARD;
  input.ki.wVk = key.vk;
  input.ki.wScan = static_cast<WORD>(::MapVirtualKeyW(key.vk, MAPVK_VK_TO_VSC));
  input.ki.dwFlags = (key.extended ? KEYEVENTF_EXTENDEDKEY : 0) |
                     (down ? 0 : KEYEVENTF_KEYUP);
  input.ki.dwExtraInfo = kInputTag;
  return input;
}

bool InjectOne(INPUT input) {
  return ::SendInput(1, &input, sizeof(INPUT)) == 1;
}

bool InjectText(const std::vector<uint8_t>& bytes) {
  const auto* utf8 = reinterpret_cast<const char*>(bytes.data() + 4);
  const int length = static_cast<int>(bytes.size() - 4);
  const int units = ::MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8,
                                         length, nullptr, 0);
  if (!units) return true;  // Ignore malformed UTF-8 like other invalid input.
  std::wstring text(units, L'\0');
  if (::MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8, length,
                            text.data(), units) != units) {
    return true;
  }

  std::vector<INPUT> inputs;
  inputs.reserve(text.size() * 2);
  for (wchar_t unit : text) {
    INPUT input{};
    input.type = INPUT_KEYBOARD;
    input.ki.wScan = static_cast<WORD>(unit);
    input.ki.dwFlags = KEYEVENTF_UNICODE;
    input.ki.dwExtraInfo = kInputTag;
    inputs.push_back(input);
    input.ki.dwFlags |= KEYEVENTF_KEYUP;
    inputs.push_back(input);
  }
  const UINT count = static_cast<UINT>(inputs.size());
  const UINT sent = ::SendInput(count, inputs.data(), sizeof(INPUT));
  if (sent == count) return true;
  // If only a prefix landed, release the final unmatched press on this desktop.
  if (sent < count && sent % 2 != 0 && OnInputDesktop()) InjectOne(inputs[sent]);
  return false;
}

LONG NormalizePixel(LONG pixel, LONG origin, LONG extent) {
  // Pick the center of this pixel's interval in the 16-bit virtual desktop.
  return static_cast<LONG>(((int64_t{pixel} - origin) * 2 + 1) * 65536 /
                           (int64_t{extent} * 2));
}

}  // namespace

thread_local Controller* Controller::hook_owner_ = nullptr;

struct Controller::ResolutionState {
  struct AppliedMode {
    DEVMODEW mode;
    screen_displays::DisplayPath path;
  };
  std::optional<DEVMODEW> original;
  std::optional<AppliedMode> applied;
  std::optional<Layout> expected;
  const Layout* before_apply = nullptr;  // Valid only during the synchronous call.
  bool notification_seen = false;
};

Controller::Controller(YieldCallback on_yield, EndCallback on_end,
                       TopologyCallback on_topology)
    : on_yield_(std::move(on_yield)), on_end_(std::move(on_end)),
      on_topology_(std::move(on_topology)) {}

Controller::~Controller() {
  Close();
}

std::optional<Controller::Binding> Controller::BindDisplay(
    const std::wstring& source, const std::wstring& target) {
  const bool remote = ::GetSystemMetrics(SM_REMOTESESSION) != 0;
  std::vector<screen_displays::DisplayPath> paths;
  MonitorSearch search{source};
  if (remote) {
    const auto displays = screen_displays::ReadRdpDisplays();
    const auto found = std::find_if(displays.begin(), displays.end(),
        [&](const auto& display) {
          return screen_displays::SameName(display.source, source) &&
                 display.target == target;
        });
    if (found == displays.end()) return std::nullopt;
    search.monitor = found->monitor;
    search.bounds = found->bounds;
  } else {
    auto active = screen_displays::ReadActivePaths();
    if (!active || !screen_displays::UniquePath(*active, source, target) ||
        !::EnumDisplayMonitors(nullptr, nullptr, FindMonitor,
                              reinterpret_cast<LPARAM>(&search)) ||
        search.matches != 1) {
      return std::nullopt;
    }
    paths = std::move(*active);
  }
  const RECT desktop = VirtualBounds();
  const RECT& b = search.bounds;
  const auto width = int64_t{desktop.right} - desktop.left;
  const auto height = int64_t{desktop.bottom} - desktop.top;
  if (width <= 0 || width > 65536 || height <= 0 || height > 65536 ||
      b.left >= b.right || b.top >= b.bottom || b.left < desktop.left ||
      b.top < desktop.top || b.right > desktop.right ||
      b.bottom > desktop.bottom) {
    return std::nullopt;
  }
  return Binding{source, target, std::move(paths), search.monitor, b, desktop, remote};
}

bool Controller::BindingIsCurrent() const {
  const Binding& binding = *binding_;
  if (binding.remote != (::GetSystemMetrics(SM_REMOTESESSION) != 0)) return false;
  if (binding.remote) {
    const auto current = BindDisplay(binding.source, binding.target);
    return current && current->remote && current->monitor == binding.monitor &&
           ::EqualRect(&current->bounds, &binding.bounds) &&
           ::EqualRect(&current->desktop, &binding.desktop);
  }
  MONITORINFOEXW info{};
  info.cbSize = sizeof(info);
  const RECT desktop = VirtualBounds();
  return ::GetMonitorInfoW(binding.monitor, &info) &&
         ::CompareStringOrdinal(info.szDevice, -1, binding.source.c_str(), -1,
                                TRUE) == CSTR_EQUAL &&
         ::EqualRect(&info.rcMonitor, &binding.bounds) &&
         ::EqualRect(&desktop, &binding.desktop);
}

bool Controller::Start(int64_t session, uint16_t display_id,
                       const std::wstring& source, const std::wstring& target) {
  if (transitioning_ || (newest_session_ && session <= *newest_session_)) return false;
  newest_session_ = session;
  Close();
  if (hook_owner_ || !display_id || !OnInputDesktop()) return false;
  binding_ = BindDisplay(source, target);
  if (!binding_) return false;

  hook_owner_ = this;
  const HMODULE module = ::GetModuleHandleW(nullptr);
  keyboard_hook_ = ::SetWindowsHookExW(WH_KEYBOARD_LL, KeyboardHook, module, 0);
  mouse_hook_ = ::SetWindowsHookExW(WH_MOUSE_LL, MouseHook, module, 0);
  timer_ = ::SetTimer(nullptr, 0, kPollMs, OnTimer);
  if (!keyboard_hook_ || !mouse_hook_ || !timer_ || !OnInputDesktop() ||
      !BindingIsCurrent()) {
    Close();
    return false;
  }
  display_id_ = display_id;
  active_session_ = session;
  return true;
}

void Controller::Stop(int64_t session) {
  // Tombstone a stop that arrives before its start. Only an exact match owns
  // the active session, irrespective of the watermark.
  if (!newest_session_ || session > *newest_session_) newest_session_ = session;
  if (active_session_ == session) Close();
}

void Controller::Close() {
  CloseGrant(false);
}

void Controller::CloseGrant(bool notify_end) {
  close_pending_ = true;
  end_pending_ |= notify_end && active_session_.has_value();
  if (transitioning_) return;
  // ChangeDisplaySettingsExW can synchronously reenter the window procedure.
  // Clear the grant first and defer any topology callbacks until restore exits.
  transitioning_ = true;
  const auto session = std::exchange(active_session_, std::nullopt);
  if (resolution_) resolution_->expected.reset();
  if (timer_) ::KillTimer(nullptr, std::exchange(timer_, 0));
  ReleaseHeld();
  held_keys_.fill(0);
  key_modifiers_.fill(0);
  synthesized_modifiers_ = 0;
  held_buttons_.fill(false);
  if (keyboard_hook_) ::UnhookWindowsHookEx(std::exchange(keyboard_hook_, nullptr));
  if (mouse_hook_) ::UnhookWindowsHookEx(std::exchange(mouse_hook_, nullptr));
  if (hook_owner_ == this) hook_owner_ = nullptr;
  RestoreResolution();
  resolution_.reset();
  binding_.reset();
  display_id_ = 0;
  yield_until_ = 0;
  yield_reported_ = false;
  physical_anchor_time_.reset();
  transitioning_ = false;
  close_pending_ = false;
  const bool ended = std::exchange(end_pending_, false);
  const bool topology = std::exchange(topology_pending_, false);
  if (ended && session && on_end_) on_end_(*session);
  if (topology && on_topology_) on_topology_();
}

Controller::ResolutionResult Controller::SetResolution(int64_t session, DWORD width,
                                                        DWORD height) {
  if (active_session_ != session) return ResolutionResult::kStale;
  if (transitioning_) return ResolutionResult::kRefused;
  transitioning_ = true;
  const auto result = ApplyResolution(width, height);
  transitioning_ = false;
  if (close_pending_ || result == ResolutionResult::kUnavailable) {
    CloseGrant(result == ResolutionResult::kUnavailable);
    return ResolutionResult::kUnavailable;
  }
  return result;
}

Controller::ResolutionResult Controller::ApplyResolution(DWORD width, DWORD height) {
  const auto& binding = *binding_;
  if (!OnInputDesktop() || !BindingIsCurrent() || !UpdateYield()) {
    return ResolutionResult::kUnavailable;
  }
  if (close_pending_) return ResolutionResult::kUnavailable;
  if (yield_until_ || ::GetSystemMetrics(SM_REMOTESESSION)) return ResolutionResult::kRefused;
  const auto before = ReadLayout();
  if (!before || !screen_displays::SameTopology(binding.paths, before->paths)) {
    return ResolutionResult::kUnavailable;
  }
  const auto index = FindSurface(*before, binding.source);
  if (!index || before->surfaces[*index].handle != binding.monitor ||
      !::EqualRect(&before->surfaces[*index].bounds, &binding.bounds) ||
      !::EqualRect(&before->desktop, &binding.desktop)) return ResolutionResult::kUnavailable;
  const auto& current = before->surfaces[*index].mode;
  const auto* path = screen_displays::UniquePath(before->paths, binding.source, binding.target);
  if (!path) return ResolutionResult::kUnavailable;
  if (resolution_ && resolution_->applied &&
      (!SameMode(current, resolution_->applied->mode) ||
       !SameSignal(*path, resolution_->applied->path))) return ResolutionResult::kUnavailable;
  if (current.dmPelsWidth == width && current.dmPelsHeight == height) return ResolutionResult::kOk;
  if (current.dmDisplayFrequency <= 1) return ResolutionResult::kRefused;

  DEVMODEW requested = current;
  if (resolution_ && resolution_->original &&
      resolution_->original->dmPelsWidth == width && resolution_->original->dmPelsHeight == height) {
    requested = *resolution_->original;
  } else {
    const auto modes = screen_displays::ReadSelectableModes(binding.source, current);
    const auto it = modes.find({width, height});
    if (it == modes.end() || it->second.dmDisplayFrequency <= 1) return ResolutionResult::kRefused;
    requested.dmPelsWidth = it->second.dmPelsWidth;
    requested.dmPelsHeight = it->second.dmPelsHeight;
    requested.dmDisplayFrequency = it->second.dmDisplayFrequency;
    requested.dmDisplayFlags = it->second.dmDisplayFlags;
  }
  auto projected = *before;
  if (!ProjectMode(projected, *index, requested)) return ResolutionResult::kRefused;
  if (close_pending_ || !OnInputDesktop()) return ResolutionResult::kUnavailable;
  const LONG tested = ChangeMode(binding.source, requested, CDS_TEST);
  const auto checked = ReadLayout();
  if (!checked || !SameLayout(*before, *checked) || !OnInputDesktop() ||
      !UpdateYield() || close_pending_) return ResolutionResult::kUnavailable;
  if (yield_until_) return ResolutionResult::kRefused;
  if (tested == DISP_CHANGE_BADMODE) return ResolutionResult::kRefused;
  if (tested != DISP_CHANGE_SUCCESSFUL || !ReleaseHeld() || close_pending_) {
    return ResolutionResult::kUnavailable;
  }
  if (yield_until_) return ResolutionResult::kRefused;
  if (!OnInputDesktop()) return ResolutionResult::kUnavailable;

  if (!resolution_) resolution_ = std::make_unique<ResolutionState>();
  auto& state = *resolution_;
  if (!state.original) state.original = current;
  state.expected = std::move(projected);
  state.before_apply = &*before;
  state.notification_seen = false;
  // Flags 0 changes the live mode only; never write a registry setting or
  // force the mode to persist across an input desktop switch.
  const LONG changed = ChangeMode(binding.source, requested, 0);
  const auto after = ReadLayout();
  state.before_apply = nullptr;
  // A genuine topology event can occur during the driver call. Record our
  // change for cleanup only if the exact selected panel really took the mode.
  if (after) {
    const auto* applied_path = screen_displays::UniquePath(after->paths, binding.source, binding.target);
    const auto applied_index = FindSurface(*after, binding.source);
    if (applied_path && applied_index && screen_displays::SamePath(*path, *applied_path) &&
        SameMode(after->surfaces[*applied_index].mode, requested)) {
      state.applied = ResolutionState::AppliedMode{
          after->surfaces[*applied_index].mode, *applied_path};
    }
  }
  if (changed != DISP_CHANGE_SUCCESSFUL || !after ||
      !SameLayout(*state.expected, *after, &binding.source) || !OnInputDesktop()) {
    state.expected.reset();
    topology_pending_ |= state.notification_seen;
    if (!close_pending_ && !state.notification_seen && changed == DISP_CHANGE_BADMODE &&
        after && SameLayout(*before, *after) && OnInputDesktop()) return ResolutionResult::kRefused;
    return ResolutionResult::kUnavailable;
  }
  binding_->monitor = after->surfaces[*index].handle;
  binding_->bounds = after->surfaces[*index].bounds;
  binding_->desktop = after->desktop;
  physical_anchor_time_.reset();
  if (state.notification_seen) state.expected.reset();
  else state.expected = std::move(*after);
  return ResolutionResult::kOk;
}

void Controller::RestoreResolution() {
  if (!binding_ || !resolution_ || !resolution_->original || !resolution_->applied ||
      ::GetSystemMetrics(SM_REMOTESESSION) || !OnInputDesktop()) return;
  const auto& binding = *binding_;
  auto layout = ReadLayout();
  if (!layout) return;
  const auto* path = screen_displays::UniquePath(layout->paths, binding.source, binding.target);
  const auto index = FindSurface(*layout, binding.source);
  const auto& original = *resolution_->original;
  const auto& applied = *resolution_->applied;
  if (!path || !index || !screen_displays::SamePath(*path, applied.path) ||
      !SameSignal(*path, applied.path) ||
      !SameMode(layout->surfaces[*index].mode, applied.mode) ||
      SameMode(layout->surfaces[*index].mode, original) ||
      !ProjectMode(*layout, *index, original) || !OnInputDesktop()) return;
  ChangeMode(binding.source, original, 0);
}

void Controller::OnTopologyChange(UINT message, WPARAM wparam, LPARAM lparam) {
  if (!screen_displays::IsTopologyChange(message, wparam, lparam) &&
      !screen_displays::IsCaptureSessionChange(message, wparam)) return;
  if (message == WM_DISPLAYCHANGE && active_session_ && !close_pending_ &&
      resolution_ && resolution_->expected && !resolution_->notification_seen) {
    auto& state = *resolution_;
    const auto& expected = *state.expected;
    const auto index = FindSurface(expected, binding_->source);
    const bool matches_target = index && MatchesDisplayChange(expected.surfaces[*index].mode, wparam, lparam);
    // A secondary monitor's change may report the primary desktop dimensions.
    // Only allow that payload if the actual, projected layout is visible.
    const bool matches_primary = std::any_of(expected.surfaces.begin(), expected.surfaces.end(), [&](const auto& s) {
      return (s.flags & MONITORINFOF_PRIMARY) && MatchesDisplayChange(s.mode, wparam, lparam);
    });
    if (matches_target || matches_primary) {
      const bool nested = std::exchange(transitioning_, true);
      state.notification_seen = true;  // Claim at most one, even on reentry.
      const auto now = ReadLayout();
      const bool matches = now && (SameLayout(expected, *now, state.before_apply ? &binding_->source : nullptr) ||
          (matches_target && state.before_apply && SameLayout(*state.before_apply, *now)));
      if (!state.before_apply) state.expected.reset();
      transitioning_ = nested;
      if (!matches) {
        topology_pending_ = true;
        CloseGrant(true);
      } else if (close_pending_) {
        CloseGrant(false);
      }
      return;
    }
  }
  topology_pending_ = true;
  CloseGrant(true);
}

Controller::InputResult Controller::Send(int64_t session,
                                         const std::vector<uint8_t>& bytes) {
  if (active_session_ != session) return InputResult::kStale;
  if (transitioning_) return InputResult::kOk;
  const auto packet = Decode(bytes, display_id_);
  if (!packet) return InputResult::kOk;
  if (!OnInputDesktop() || !BindingIsCurrent() || !UpdateYield()) {
    Close();
    return InputResult::kUnavailable;
  }
  if (yield_until_) return InputResult::kOk;
  bool ok;
  switch (packet->kind) {
    case kKey:
      ok = ApplyKey(packet->hid, packet->down, packet->modifiers);
      break;
    case kText:
      ok = InjectText(bytes);
      break;
    case kShortcut:
      ok = ApplyShortcut(bytes[2]);
      break;
    default:
      ok = ApplyPointer(packet->kind, packet->button, packet->down, packet->x,
                        packet->y);
  }
  if (ok) return InputResult::kOk;
  Close();
  return InputResult::kUnavailable;
}

bool Controller::SendKeys(const uint32_t* usages, size_t count, bool tap) {
  INPUT events[2 * (std::size(kModifierKeys) + 1)]{};
  for (size_t i = 0; i < count; ++i) {
    const Key key = MapKey(usages[i]);
    events[i] = KeyEvent(key, true);
    if (tap) events[2 * count - 1 - i] = KeyEvent(key, false);
  }
  const auto total = static_cast<UINT>(tap ? 2 * count : count);
  const UINT sent = ::SendInput(total, events, sizeof(INPUT));
  // Record exactly the presses that Windows accepted. Close() releases any
  // unmatched presses if a batch was only partly accepted.
  for (size_t i = 0; i < count && i < sent; ++i) {
    if (!tap || sent <= 2 * count - 1 - i) {
      held_keys_[events[i].ki.wVk] = usages[i];
    }
  }
  return sent == total;
}

bool Controller::ApplyKey(uint32_t hid, bool down, uint8_t modifiers) {
  const Key key = MapKey(hid);
  const auto owned = held_keys_[key.vk];
  const bool is_modifier = hid >= kLeftModifierHid && hid <= 0xE7;
  if (!down) {
    // A bare modifier-up does not release a key held by a bitmap chord.
    if (hid >= kLeftModifierHid && hid < kLeftModifierHid + 4 &&
        (synthesized_modifiers_ & (1u << (hid - kLeftModifierHid)))) return true;
    return owned != hid || (ReleaseKey(key.vk) && ReleaseUnusedModifiers());
  }
  if (owned && owned != hid) return true;
  if (!owned && (::GetAsyncKeyState(key.vk) & 0x8000)) return true;
  if (owned && is_modifier && hid < kLeftModifierHid + 4) {
    const auto bit = static_cast<uint8_t>(1u << (hid - kLeftModifierHid));
    if (synthesized_modifiers_ & bit) {
      synthesized_modifiers_ &= ~bit;  // Transfer ownership to the explicit key.
      return true;
    }
  }

  uint32_t usages[std::size(kModifierKeys) + 1];
  size_t count = 0;
  uint8_t added = 0;
  const uint8_t requested = is_modifier ? 0 : owned ? key_modifiers_[key.vk] : modifiers;
  for (size_t i = 0; i < std::size(kModifierKeys); ++i) {
    const auto bit = static_cast<uint8_t>(1u << i);
    if (!(requested & bit)) continue;
    const auto& keys = kModifierKeys[i];
    for (WORD vk : keys) {
      if (!held_keys_[vk] && (::GetAsyncKeyState(vk) & 0x8000)) return true;
    }
    if (!held_keys_[keys[0]] && !held_keys_[keys[1]]) {
      usages[count++] = kLeftModifierHid + static_cast<uint32_t>(i);
      added |= bit;
    }
  }
  usages[count++] = hid;
  if (!SendKeys(usages, count, false)) return false;
  key_modifiers_[key.vk] = requested;
  synthesized_modifiers_ |= added;
  return true;
}

bool Controller::ApplyShortcut(uint8_t id) {
  const uint32_t hid = kShortcutKeys[id - 1];
  const WORD key = MapKey(hid).vk;
  if (held_keys_[key] || (::GetAsyncKeyState(key) & 0x8000)) return true;

  const bool needs_ctrl = id <= 6;
  bool has_ctrl = false;
  for (size_t i = 0; i < std::size(kModifierKeys); ++i) {
    for (WORD vk : kModifierKeys[i]) {
      if (i == 0 && needs_ctrl && held_keys_[vk]) {
        has_ctrl = true;
      } else if (held_keys_[vk] || (::GetAsyncKeyState(vk) & 0x8000)) {
        return true;  // Do not turn a semantic shortcut into a different chord.
      }
    }
  }
  const uint32_t usages[]{kLeftModifierHid, hid};
  if (needs_ctrl && !has_ctrl) return SendKeys(usages, 2, true);
  return SendKeys(&hid, 1, true);
}

bool Controller::ApplyPointer(uint8_t kind, uint8_t button, bool down, float x,
                              float y) {
  if (kind == kButton && (held_buttons_[button] == down ||
      (down && (::GetAsyncKeyState(kButtons[button].vk) & 0x8000)))) {
    return true;
  }

  POINT point{};
  const Binding& binding = *binding_;
  const RECT& b = binding.bounds;
  const LONG width = b.right - b.left;
  const LONG height = b.bottom - b.top;
  if (kind == kAbsolute || (kind == kButton && x != -1.0f)) {
    point.x = b.left + std::lround(double{x} * (width - 1));
    point.y = b.top + std::lround(double{y} * (height - 1));
  } else {
    if (!::GetCursorPos(&point)) return false;
    if (kind == kRelative) {
      point.x = static_cast<LONG>(std::clamp<int64_t>(
          int64_t{point.x} + std::lround(double{x} * width), b.left, b.right - 1));
      point.y = static_cast<LONG>(std::clamp<int64_t>(
          int64_t{point.y} + std::lround(double{y} * height), b.top, b.bottom - 1));
    }
  }
  if (!::PtInRect(&b, point) ||
      ::MonitorFromPoint(point, MONITOR_DEFAULTTONULL) != binding.monitor) {
    return true;
  }
  RECT clip{};
  if (!::GetClipCursor(&clip)) return false;
  if (!::PtInRect(&clip, point)) return true;

  // Pin cursor-relative buttons/wheels with an absolute move in the same
  // input batch. Windows inserts its events without interleaving other input.
  INPUT inputs[3] = {MouseEvent(MOUSEEVENTF_MOVE | MOUSEEVENTF_ABSOLUTE |
                                MOUSEEVENTF_VIRTUALDESK)};
  inputs[0].mi.dx = NormalizePixel(point.x, binding.desktop.left,
                                   binding.desktop.right - binding.desktop.left);
  inputs[0].mi.dy = NormalizePixel(point.y, binding.desktop.top,
                                   binding.desktop.bottom - binding.desktop.top);
  UINT count = 1;
  if (kind == kButton) {
    const Button& mapping = kButtons[button];
    inputs[count++] = MouseEvent(down ? mapping.down : mapping.up);
  } else if (kind == kScroll) {
    const auto add_wheel = [&](float delta, DWORD flag) {
      const LONG units = std::lround(double{delta} * WHEEL_DELTA);
      if (units) {
        inputs[count] = MouseEvent(flag);
        inputs[count++].mi.mouseData = static_cast<DWORD>(units);
      }
    };
    add_wheel(y, MOUSEEVENTF_WHEEL);
    add_wheel(x, MOUSEEVENTF_HWHEEL);
    if (count == 1) return true;
  }
  if (::SendInput(count, inputs, sizeof(INPUT)) != count) return false;
  if (kind == kButton) held_buttons_[button] = down;
  return true;
}

bool Controller::ReleaseKey(size_t vk) {
  if (!held_keys_[vk]) return true;
  if (!InjectOne(KeyEvent(MapKey(held_keys_[vk]), false))) return false;
  held_keys_[vk] = 0;
  return true;
}

bool Controller::ReleaseUnusedModifiers() {
  if (!synthesized_modifiers_) return true;
  uint8_t requested = 0;
  for (size_t vk = 0; vk < held_keys_.size(); ++vk) {
    if (held_keys_[vk]) requested |= key_modifiers_[vk];
  }
  for (size_t i = std::size(kModifierKeys); i-- > 0;) {
    const auto bit = static_cast<uint8_t>(1u << i);
    if (!(synthesized_modifiers_ & bit)) continue;
    const WORD left = kModifierKeys[i][0];
    if (held_keys_[left] && (requested & bit)) continue;
    if (!ReleaseKey(left)) return false;
    synthesized_modifiers_ &= ~bit;
  }
  return true;
}

bool Controller::ReleaseButton(size_t button) {
  if (!held_buttons_[button]) return true;
  if (!InjectOne(MouseEvent(kButtons[button].up))) return false;
  held_buttons_[button] = false;
  return true;
}

bool Controller::ReleaseHeld() {
  // Don't inject cleanup on another desktop, including the lock/UAC desktop.
  if (std::none_of(held_keys_.begin(), held_keys_.end(), [](auto hid) { return hid != 0; }) &&
      std::none_of(held_buttons_.begin(), held_buttons_.end(), [](bool held) { return held; })) {
    return true;
  }
  if (!OnInputDesktop()) return false;
  bool ok = true;
  for (size_t vk = 0; vk < held_keys_.size(); ++vk) {
    if (!ReleaseKey(vk)) ok = false;
  }
  for (size_t button = 0; button < held_buttons_.size(); ++button) {
    if (!ReleaseButton(button)) ok = false;
  }
  return ok;
}

void Controller::NoteLocalInput() {
  if (active_session_) yield_until_ = ::GetTickCount64() + kYieldMs;
}

bool Controller::UpdateYield() {
  if (!yield_until_) return ReleaseUnusedModifiers();
  if (!ReleaseHeld()) return false;
  synthesized_modifiers_ = 0;
  const bool active = ::GetTickCount64() < yield_until_;
  if (!active) yield_until_ = 0;
  if (active == yield_reported_) return true;
  yield_reported_ = active;
  on_yield_(*active_session_, active);
  return true;
}

void CALLBACK Controller::OnTimer(HWND, UINT, UINT_PTR id, DWORD) {
  auto* self = hook_owner_;
  if (!self || self->timer_ != id || !self->active_session_ || self->transitioning_) return;
  if (OnInputDesktop() && self->BindingIsCurrent() && self->UpdateYield()) return;
  self->CloseGrant(true);
}

LRESULT CALLBACK Controller::KeyboardHook(int code, WPARAM message, LPARAM data) {
  if (code == HC_ACTION && hook_owner_) {
    auto& self = *hook_owner_;
    const auto& key = *reinterpret_cast<const KBDLLHOOKSTRUCT*>(data);
    const bool injected = (key.flags & (LLKHF_INJECTED | LLKHF_LOWER_IL_INJECTED)) != 0;
    if (!injected || key.dwExtraInfo != kInputTag) {
      // If another input source touches this key, we no longer own its state.
      if (key.vkCode < self.held_keys_.size()) self.held_keys_[key.vkCode] = 0;
      if (key.vkCode == VK_CONTROL) self.held_keys_[VK_LCONTROL] = self.held_keys_[VK_RCONTROL] = 0;
      if (key.vkCode == VK_SHIFT) self.held_keys_[VK_LSHIFT] = self.held_keys_[VK_RSHIFT] = 0;
      if (key.vkCode == VK_MENU) self.held_keys_[VK_LMENU] = self.held_keys_[VK_RMENU] = 0;
      // Skip ghost VKs and F13-F24 firmware/keep-awake reports as upstream.
      if (!injected && key.vkCode && key.vkCode < 0xFF && key.vkCode != VK_PACKET &&
          (key.vkCode < VK_F13 || key.vkCode > VK_F24)) {
        self.NoteLocalInput();
      }
    }
  }
  return ::CallNextHookEx(nullptr, code, message, data);
}

LRESULT CALLBACK Controller::MouseHook(int code, WPARAM message, LPARAM data) {
  if (code == HC_ACTION && hook_owner_) {
    auto& self = *hook_owner_;
    const auto& mouse = *reinterpret_cast<const MSLLHOOKSTRUCT*>(data);
    const bool injected = (mouse.flags & (LLMHF_INJECTED | LLMHF_LOWER_IL_INJECTED)) != 0;
    if (!injected || mouse.dwExtraInfo != kInputTag) {
      switch (message) {
        case WM_LBUTTONDOWN:
        case WM_LBUTTONUP: self.held_buttons_[0] = false; break;
        case WM_RBUTTONDOWN:
        case WM_RBUTTONUP: self.held_buttons_[1] = false; break;
        case WM_MBUTTONDOWN:
        case WM_MBUTTONUP: self.held_buttons_[2] = false; break;
      }
    }
    if (injected) {
      if (message == WM_MOUSEMOVE) self.physical_anchor_time_.reset();
    } else if (message == WM_MOUSEMOVE) {
      const auto now = ::GetTickCount64();
      if (!self.physical_anchor_time_ || now - *self.physical_anchor_time_ > kMoveWindowMs) {
        self.physical_anchor_ = mouse.pt;
        self.physical_anchor_time_ = now;
      } else if (std::abs(int64_t{mouse.pt.x} - self.physical_anchor_.x) >= kMoveThresholdPx ||
                 std::abs(int64_t{mouse.pt.y} - self.physical_anchor_.y) >= kMoveThresholdPx) {
        self.physical_anchor_ = mouse.pt;
        self.physical_anchor_time_ = now;
        self.NoteLocalInput();
      }
    } else if (message == WM_LBUTTONDOWN || message == WM_LBUTTONUP ||
               message == WM_RBUTTONDOWN || message == WM_RBUTTONUP ||
               message == WM_MBUTTONDOWN || message == WM_MBUTTONUP ||
               message == WM_XBUTTONDOWN || message == WM_XBUTTONUP ||
               message == WM_MOUSEWHEEL || message == WM_MOUSEHWHEEL) {
      self.NoteLocalInput();
    }
  }
  return ::CallNextHookEx(nullptr, code, message, data);
}

}  // namespace screen_control
