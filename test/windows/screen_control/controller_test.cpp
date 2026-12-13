// Keep these checks active in Release as well as Debug.
#undef NDEBUG
#include <windows.h>
#include <wtsapi32.h>
#include <cassert>
#include <cstdio>
#include <cstring>
#include <functional>
#include <limits>
#include <string>
#include <utility>
#include <vector>

namespace {
HMONITOR test_monitor = reinterpret_cast<HMONITOR>(1);
POINT cursor{-50, 40};
RECT test_bounds{-100, 0, 0, 100};
RECT test_desktop{-100, 0, 200, 100};
ULONG64 test_ticks = 1000;
bool hook_failure = false, test_desktop_lost = false, inject_failure = false;
HOOKPROC keyboard_hook = nullptr, mouse_hook = nullptr;
TIMERPROC timer = nullptr;
std::vector<INPUT> test_inputs;
HMONITOR other_monitor = reinterpret_cast<HMONITOR>(2);
RECT other_test_bounds{0, 0, 1920, 1080};
bool second_display = false, clone = false, remote_session = false;
UINT32 target_id = 10;
std::wstring target_name = L"target";
DEVMODEW test_mode{}, other_mode{};
std::vector<DEVMODEW> available;
std::vector<std::pair<DWORD, DEVMODEW>> changes;
LONG test_status = DISP_CHANGE_SUCCESSFUL, apply_status = DISP_CHANGE_SUCCESSFUL;
std::function<void()> before_change, after_change, during_test;
bool changing = false;
WTS_CONNECTSTATE_CLASS session_state = WTSActive;
DWORD session_state_bytes = sizeof(session_state);
BOOL session_query_ok = TRUE;
bool session_has_buffer = true;
unsigned freed_session_buffers = 0;

BOOL FakeSessionInfo(HANDLE server, DWORD session, WTS_INFO_CLASS info,
                     LPWSTR* buffer, DWORD* bytes) {
  assert(server == WTS_CURRENT_SERVER_HANDLE && session == WTS_CURRENT_SESSION &&
         info == WTSConnectState);
  *buffer = session_has_buffer ? reinterpret_cast<LPWSTR>(&session_state) : nullptr;
  *bytes = session_state_bytes;
  return session_query_ok;
}

void FakeFreeSessionInfo(void* buffer) {
  assert(buffer == &session_state);
  ++freed_session_buffers;
}

BOOL FakeEnum(HDC, const RECT*, MONITORENUMPROC read, LPARAM data) {
  return read(test_monitor, nullptr, &test_bounds, data) &&
         (!second_display || read(other_monitor, nullptr, &other_test_bounds, data));
}
BOOL FakeInfo(HMONITOR monitor, MONITORINFOEXW* info) {
  const bool other = monitor == other_monitor;
  if (monitor != test_monitor && !other) return FALSE;
  info->rcMonitor = other ? other_test_bounds : test_bounds;
  info->dwFlags = (other || !second_display) ? MONITORINFOF_PRIMARY : 0;
  wcscpy_s(info->szDevice, other ? L"other-source" : L"source");
  return TRUE;
}
LONG FakeDisplaySizes(UINT32 flags, UINT32* paths, UINT32* modes) {
  assert(flags == QDC_ONLY_ACTIVE_PATHS);
  *paths = 1u + second_display + clone;
  *modes = 0;
  return ERROR_SUCCESS;
}
LONG FakeDisplayPaths(UINT32 flags, UINT32* count, DISPLAYCONFIG_PATH_INFO* paths,
                      UINT32*, DISPLAYCONFIG_MODE_INFO*, DISPLAYCONFIG_TOPOLOGY_ID*) {
  assert(flags == QDC_ONLY_ACTIVE_PATHS);
  assert(*count == 1u + second_display + clone);
  for (UINT32 i = 0; i < *count; ++i) {
    const bool other = i == 1 && second_display;
    paths[i].sourceInfo.id = other ? 2u : 1u;
    paths[i].targetInfo.id = i == 0 ? target_id : (other ? 20u : 30u);
    paths[i].targetInfo.targetAvailable = TRUE;
    paths[i].targetInfo.refreshRate = {other ? other_mode.dmDisplayFrequency :
                                            test_mode.dmDisplayFrequency, 1};
  }
  return ERROR_SUCCESS;
}
LONG FakeDeviceInfo(DISPLAYCONFIG_DEVICE_INFO_HEADER* header) {
  if (header->type == DISPLAYCONFIG_DEVICE_INFO_GET_SOURCE_NAME) {
    auto* name = reinterpret_cast<DISPLAYCONFIG_SOURCE_DEVICE_NAME*>(header);
    wcscpy_s(name->viewGdiDeviceName, header->id == 2 ? L"other-source" : L"source");
  } else {
    assert(header->type == DISPLAYCONFIG_DEVICE_INFO_GET_TARGET_NAME);
    auto* name = reinterpret_cast<DISPLAYCONFIG_TARGET_DEVICE_NAME*>(header);
    wcscpy_s(name->monitorDevicePath, header->id == 20 ? L"other-target" :
                                      header->id == 30 ? L"clone" : target_name.c_str());
  }
  return ERROR_SUCCESS;
}
BOOL FakeMode(LPCWSTR source, DWORD index, DEVMODEW* mode) {
  assert(source && mode->dmSize == sizeof(DEVMODEW));
  if (index == ENUM_CURRENT_SETTINGS) {
    *mode = wcscmp(source, L"source") == 0 ? test_mode : other_mode;
    return TRUE;
  }
  if (index >= available.size()) return FALSE;
  *mode = available[index];
  return TRUE;
}
LONG FakeChangeMode(LPCWSTR source, DEVMODEW* mode, HWND window, DWORD flags, LPVOID extra) {
  assert(!changing && wcscmp(source, L"source") == 0 && !window && !extra);
  assert(mode->dmSize == sizeof(DEVMODEW) && mode->dmDriverExtra == 0);
  assert(flags == CDS_TEST || flags == 0);
  changing = true;
  changes.emplace_back(flags, *mode);
  if (flags == CDS_TEST) {
    if (during_test) during_test();
    changing = false;
    return test_status;
  }
  if (before_change) before_change();
  if (apply_status == DISP_CHANGE_SUCCESSFUL) {
    test_mode = *mode;
    test_bounds = {test_mode.dmPosition.x, test_mode.dmPosition.y,
              test_mode.dmPosition.x + static_cast<LONG>(test_mode.dmPelsWidth),
              test_mode.dmPosition.y + static_cast<LONG>(test_mode.dmPelsHeight)};
    if (second_display) ::UnionRect(&test_desktop, &test_bounds, &other_test_bounds);
    else test_desktop = test_bounds;
  }
  if (after_change) after_change();
  changing = false;
  return apply_status;
}
int FakeMetric(int i) {
  switch (i) {
    case SM_XVIRTUALSCREEN: return test_desktop.left;
    case SM_YVIRTUALSCREEN: return test_desktop.top;
    case SM_CXVIRTUALSCREEN: return test_desktop.right - test_desktop.left;
    case SM_CYVIRTUALSCREEN: return test_desktop.bottom - test_desktop.top;
    case SM_REMOTESESSION: return remote_session;
  }
  return 0;
}
HDESK FakeDesktop(DWORD) { return reinterpret_cast<HDESK>(1); }
const wchar_t* test_input_desktop = L"Default";
const wchar_t* test_thread_desktop = L"Default";
bool desktop_query_ok = true;
unsigned closed_input_desktops = 0;
HDESK FakeInputDesktop(DWORD, BOOL, ACCESS_MASK) {
  return test_desktop_lost ? nullptr : reinterpret_cast<HDESK>(2);
}
BOOL FakeDesktopInfo(HANDLE handle, int index, void* data, DWORD size,
                     LPDWORD needed) {
  assert(index == UOI_NAME && (handle == FakeDesktop(0) ||
                             handle == reinterpret_cast<HDESK>(2)));
  const auto* name = handle == FakeDesktop(0) ? test_thread_desktop : test_input_desktop;
  const auto bytes = static_cast<DWORD>((wcslen(name) + 1) * sizeof(wchar_t));
  if (needed) *needed = bytes;
  if (!desktop_query_ok || size < bytes) return FALSE;
  std::memcpy(data, name, bytes);
  return TRUE;
}
BOOL FakeClose(HDESK desktop) {
  assert(desktop == reinterpret_cast<HDESK>(2));
  ++closed_input_desktops;
  return TRUE;
}
HHOOK FakeHook(int type, HOOKPROC hook, HINSTANCE, DWORD) {
  if (type == WH_MOUSE_LL && hook_failure) return nullptr;
  (type == WH_MOUSE_LL ? mouse_hook : keyboard_hook) = hook;
  return reinterpret_cast<HHOOK>(static_cast<INT_PTR>(type));
}
BOOL FakeUnhook(HHOOK) { return TRUE; }
UINT_PTR FakeTimer(HWND, UINT_PTR, UINT, TIMERPROC callback) {
  timer = callback;
  return 1;
}
BOOL FakeKill(HWND, UINT_PTR) { return TRUE; }
ULONGLONG FakeNow() { return test_ticks; }
int local_key_down = 'B';
SHORT FakeAsync(int vk) {
  return vk == local_key_down ? static_cast<SHORT>(0x8000) : 0;
}
BOOL FakeCursor(POINT* point) { *point = cursor; return TRUE; }
BOOL FakeClip(RECT* clip) { *clip = test_desktop; return TRUE; }
HMONITOR FakeMonitor(POINT point, DWORD) {
  return ::PtInRect(&test_bounds, point) ? test_monitor : nullptr;
}
UINT inject_prefix = 0;
UINT FakeSend(UINT count, INPUT* inputs, int) {
  if (inject_failure) return 0;
  if (inject_prefix && inject_prefix < count) count = inject_prefix;
  test_inputs.insert(test_inputs.end(), inputs, inputs + count);
  return count;
}
LRESULT FakeNext(HHOOK, int, WPARAM, LPARAM) { return 0; }
}  // namespace

DPI_AWARENESS_CONTEXT FakeDpiContext(DPI_AWARENESS_CONTEXT) {
  return DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2;
}

#define SetThreadDpiAwarenessContext FakeDpiContext
#define GetDisplayConfigBufferSizes FakeDisplaySizes
#define QueryDisplayConfig FakeDisplayPaths
#define DisplayConfigGetDeviceInfo FakeDeviceInfo
#define EnumDisplaySettingsW FakeMode
#define ChangeDisplaySettingsExW FakeChangeMode
#define EnumDisplayMonitors FakeEnum
#define GetMonitorInfoW FakeInfo
#define GetSystemMetrics FakeMetric
#define GetThreadDesktop FakeDesktop
#define OpenInputDesktop FakeInputDesktop
#define GetUserObjectInformationW FakeDesktopInfo
#define CloseDesktop FakeClose
#define SetWindowsHookExW FakeHook
#define UnhookWindowsHookEx FakeUnhook
#define SetTimer FakeTimer
#define KillTimer FakeKill
#define GetTickCount64 FakeNow
#define GetAsyncKeyState FakeAsync
#define GetCursorPos FakeCursor
#define GetClipCursor FakeClip
#define MonitorFromPoint FakeMonitor
#define SendInput FakeSend
#define CallNextHookEx FakeNext
#define WTSQuerySessionInformationW FakeSessionInfo
#define WTSFreeMemory FakeFreeSessionInfo
#include "screen_control_win32.cpp"

std::vector<uint8_t> Pointer(uint8_t kind, uint8_t display, float x, float y) {
  std::vector<uint8_t> packet{16, kind, display, 0};
  if (kind == 3) packet.insert(packet.end(), {0, 1});
  const auto offset = packet.size();
  packet.resize(offset + 8);
  std::memcpy(packet.data() + offset, &x, 4);
  std::memcpy(packet.data() + offset + 4, &y, 4);
  return packet;
}

void TestInput() {
  using Controller = screen_control::Controller;
  using Status = Controller::InputResult;
  std::vector<std::pair<int64_t, bool>> yields;
  std::vector<int64_t> ended;
  Controller control(
      [&](auto id, auto active) { yields.emplace_back(id, active); },
      [&](auto id) { ended.push_back(id); });
  const std::vector<uint8_t> a_down{16, 5, 4, 0, 0, 0, 1, 0};
  const std::vector<uint8_t> b_down{16, 5, 5, 0, 0, 0, 1, 0};
  const std::vector<uint8_t> a_up{16, 5, 4, 0, 0, 0, 0, 0};
  assert(!control.Start(1, 7, L"source", L"bad"));
  hook_failure = true;
  assert(!control.Start(2, 7, L"source", L"target"));
  hook_failure = false;
  assert(control.Start(3, 7, L"source", L"target"));
  assert(!control.Start(3, 7, L"source", L"target"));
  control.Stop(2);
  assert(control.Send(2, a_down) == Status::kStale);
  assert(control.Send(3, a_up) == Status::kOk && test_inputs.empty());
  assert(control.Send(3, b_down) == Status::kOk && test_inputs.empty());
  assert(control.Send(3, Pointer(1, 8, 1, 1)) == Status::kOk && test_inputs.empty());
  assert(control.Send(3, Pointer(1, 7, std::numeric_limits<float>::quiet_NaN(), 1)) == Status::kOk && test_inputs.empty());
  auto trailing = Pointer(1, 7, 1, 1);
  trailing.push_back(0);
  assert(control.Send(3, trailing) == Status::kOk && test_inputs.empty());
  auto modified = a_down;
  modified[7] = 0x10;
  assert(control.Send(3, modified) == Status::kOk && test_inputs.empty());
  cursor = {25, 25};
  assert(control.Send(3, Pointer(3, 7, -1, -1)) == Status::kOk && test_inputs.empty());
  assert(control.Send(3, Pointer(4, 7, 1, 1)) == Status::kOk && test_inputs.empty());
  cursor = {-50, 25};
  assert(control.Send(3, Pointer(3, 7, -1, -1)) == Status::kOk && test_inputs.size() == 2);
  assert(test_inputs[1].mi.dwFlags == MOUSEEVENTF_LEFTDOWN);
  assert(control.Send(3, a_down) == Status::kOk && test_inputs.size() == 3);
  KBDLLHOOKSTRUCT activity{};
  activity.vkCode = 'B';
  activity.flags = LLKHF_INJECTED;
  keyboard_hook(HC_ACTION, WM_KEYDOWN, reinterpret_cast<LPARAM>(&activity));
  timer(nullptr, WM_TIMER, 1, 0);
  assert(yields.empty());
  activity.vkCode = 'A';
  activity.flags = 0;
  keyboard_hook(HC_ACTION, WM_KEYDOWN, reinterpret_cast<LPARAM>(&activity));
  timer(nullptr, WM_TIMER, 1, 0);
  assert(yields.size() == 1 && yields[0].first == 3 && yields[0].second);
  assert(test_inputs.size() == 4 && test_inputs.back().mi.dwFlags == MOUSEEVENTF_LEFTUP);
  assert(control.Send(3, a_down) == Status::kOk && test_inputs.size() == 4);
  test_ticks += 2999;
  timer(nullptr, WM_TIMER, 1, 0);
  assert(yields.size() == 1);
  ++test_ticks;
  timer(nullptr, WM_TIMER, 1, 0);
  assert(yields.size() == 2 && !yields.back().second);
  assert(control.Send(3, a_down) == Status::kOk && test_inputs.size() == 5);
  control.Close();
  assert(test_inputs.size() == 6 && test_inputs.back().ki.dwFlags == KEYEVENTF_KEYUP);
  assert(control.Send(3, a_down) == Status::kStale);
  control.Stop(4);
  assert(!control.Start(4, 7, L"source", L"target"));
  assert(control.Start(5, 7, L"source", L"target"));
  test_desktop_lost = true;
  timer(nullptr, WM_TIMER, 1, 0);
  assert(control.Send(5, a_down) == Status::kStale && test_inputs.size() == 6);
  assert(ended == std::vector<int64_t>{5});
  test_desktop_lost = false;
  assert(control.Start(6, 7, L"source", L"target"));
  inject_failure = true;
  assert(control.Send(6, a_down) == Status::kUnavailable);
  assert(control.Send(6, a_down) == Status::kStale);
  inject_failure = false;

  assert(control.Start(7, 7, L"source", L"target"));
  const auto move = [&](LONG x, DWORD flags) {
    MSLLHOOKSTRUCT motion{};
    motion.pt = {x, 40};
    motion.flags = flags;
    mouse_hook(HC_ACTION, WM_MOUSEMOVE, reinterpret_cast<LPARAM>(&motion));
    test_ticks += 10;
  };
  move(-90, 0);
  move(-20, LLMHF_INJECTED);
  move(-22, 0);
  move(-24, 0);
  timer(nullptr, WM_TIMER, 1, 0);
  assert(yields.size() == 2);
  move(-44, 0);
  timer(nullptr, WM_TIMER, 1, 0);
  assert(yields.size() == 3 && yields.back().first == 7 && yields.back().second);
}

using Controller = screen_control::Controller;
using Resolution = Controller::ResolutionResult;
constexpr uint32_t kWidth = 1920, kHeight = 1080;
constexpr uint32_t kSmallWidth = 1280, kSmallHeight = 720;
const std::vector<uint8_t> kKeyDown{16, 5, 4, 0, 0, 0, 1, 0};

DEVMODEW Mode(DWORD width, DWORD height, DWORD hz, LONG x = 0) {
  DEVMODEW mode{};
  mode.dmSize = sizeof(mode);
  mode.dmFields = DM_POSITION | DM_DISPLAYORIENTATION | DM_BITSPERPEL |
                  DM_PELSWIDTH | DM_PELSHEIGHT | DM_DISPLAYFLAGS |
                  DM_DISPLAYFREQUENCY | DM_DISPLAYFIXEDOUTPUT;
  mode.dmPosition.x = x;
  mode.dmPelsWidth = width;
  mode.dmPelsHeight = height;
  mode.dmBitsPerPel = 32;
  mode.dmDisplayOrientation = DMDO_90;
  mode.dmDisplayFixedOutput = DMDFO_STRETCH;
  mode.dmDisplayFrequency = hz;
  return mode;
}

void ResetDisplay() {
  test_monitor = reinterpret_cast<HMONITOR>(1);
  second_display = clone = remote_session = test_desktop_lost = inject_failure = false;
  target_id = 10;
  target_name = L"target";
  test_bounds = {0, 0, kWidth, kHeight};
  test_desktop = test_bounds;
  other_test_bounds = test_bounds;
  test_mode = Mode(kWidth, kHeight, 75);
  other_mode = Mode(kWidth, kHeight, 60);
  available = {Mode(kWidth, kHeight, 120), Mode(kSmallWidth, kSmallHeight, 60),
               Mode(kSmallWidth, kSmallHeight, 144), Mode(1024, 768, 60)};
  changes.clear();
  test_inputs.clear();
  test_status = apply_status = DISP_CHANGE_SUCCESSFUL;
  before_change = after_change = during_test = nullptr;
}

void DisplayEvent(Controller& control, DWORD width = kSmallWidth,
                  DWORD height = kSmallHeight) {
  control.OnTopologyChange(WM_DISPLAYCHANGE, 32, MAKELPARAM(width, height));
}

void DeviceEvent(Controller& control, const GUID& interface_id) {
  DEV_BROADCAST_DEVICEINTERFACE_W device{};
  device.dbcc_size = sizeof(device);
  device.dbcc_devicetype = DBT_DEVTYP_DEVICEINTERFACE;
  device.dbcc_classguid = interface_id;
  control.OnTopologyChange(WM_DEVICECHANGE, DBT_DEVICEREMOVECOMPLETE,
                           reinterpret_cast<LPARAM>(&device));
}

void TestResolutionAndRestore() {
  ResetDisplay();
  second_display = true;
  test_mode = Mode(kWidth, kHeight, 75, kWidth);
  test_bounds = {kWidth, 0, kWidth * 2, kHeight};
  ::UnionRect(&test_desktop, &test_bounds, &other_test_bounds);
  unsigned topology = 0;
  std::vector<int64_t> ended;
  Controller control([](auto, auto) {}, [&](auto s) { ended.push_back(s); },
                     [&] { ++topology; });
  assert(control.Start(1, 7, L"source", L"target"));
  assert(control.SetResolution(2, kSmallWidth, kSmallHeight) == Resolution::kStale);
  assert(control.SetResolution(1, 0, kSmallHeight) == Resolution::kRefused);
  assert(control.SetResolution(1, kWidth, kHeight) == Resolution::kOk);
  assert(changes.empty());
  assert(control.Send(1, kKeyDown) == Controller::InputResult::kOk);
  assert(control.Send(1, Pointer(3, 7, 0, 0)) == Controller::InputResult::kOk);
  const auto initial_inputs = test_inputs.size();
  // Exercise notification delivery before the driver has changed its mode.
  before_change = [&] {
    assert(test_inputs.size() == initial_inputs + 2);
    assert(test_inputs[initial_inputs].ki.dwFlags == KEYEVENTF_KEYUP);
    assert(test_inputs[initial_inputs + 1].mi.dwFlags == MOUSEEVENTF_LEFTUP);
    DisplayEvent(control);
    assert(control.Send(1, kKeyDown) == Controller::InputResult::kOk);
    assert(test_inputs.size() == initial_inputs + 2);
    assert(control.SetResolution(1, 1024, 768) == Resolution::kRefused);
  };
  after_change = [&] { test_monitor = reinterpret_cast<HMONITOR>(3); };
  assert(control.SetResolution(1, kSmallWidth, kSmallHeight) == Resolution::kOk);
  before_change = after_change = nullptr;
  assert(topology == 0 && ended.empty() && changes.size() == 2);
  assert(changes[0].first == CDS_TEST && changes[1].first == 0);
  assert(test_mode.dmDisplayFrequency == 144 && test_mode.dmPosition.x == kWidth);
  // Refresh the physical pointer mapping, including a changed HMONITOR.
  assert(control.Send(1, Pointer(1, 7, 1, 1)) == Controller::InputResult::kOk);
  assert(test_inputs.back().mi.dx > 65500);
  assert(test_inputs.back().mi.dy > 43000 && test_inputs.back().mi.dy < 44000);

  assert(control.SetResolution(1, 1024, 768) == Resolution::kOk);
  // A secondary display's OS notification can report the primary dimensions.
  DisplayEvent(control, kWidth, kHeight);
  assert(topology == 0 && ended.empty());
  after_change = [&] {
    assert(control.Send(1, kKeyDown) == Controller::InputResult::kStale);
    DisplayEvent(control, kWidth, kHeight);
  };
  control.Stop(1);
  assert(changes.size() == 5 && changes.back().first == 0);
  assert(test_mode.dmPelsWidth == kWidth && test_mode.dmPelsHeight == kHeight);
  assert(test_mode.dmPosition.x == kWidth && test_mode.dmPosition.y == 0);
  assert(test_mode.dmDisplayFrequency == 75 && test_mode.dmDisplayOrientation == DMDO_90);
  assert(test_mode.dmDisplayFixedOutput == DMDFO_STRETCH && test_mode.dmBitsPerPel == 32);
  assert(topology == 1 && ended.empty());
}

void TestRefusalsAndDriverFailures() {
  ResetDisplay();
  size_t ended = 0;
  Controller control([](auto, auto) {}, [&](auto session) { assert(session == 1); ++ended; });
  assert(control.Start(1, 7, L"source", L"target"));
  assert(control.SetResolution(1, 800, 600) == Resolution::kRefused);
  assert(changes.empty());
  KBDLLHOOKSTRUCT activity{};
  activity.vkCode = 'A';
  keyboard_hook(HC_ACTION, WM_KEYDOWN, reinterpret_cast<LPARAM>(&activity));
  assert(control.SetResolution(1, kSmallWidth, kSmallHeight) == Resolution::kRefused);
  assert(changes.empty());
  test_ticks += 3000;
  assert(changes.empty());
  test_status = DISP_CHANGE_BADMODE;
  assert(control.SetResolution(1, kSmallWidth, kSmallHeight) == Resolution::kRefused);
  assert(changes.size() == 1 && changes[0].first == CDS_TEST);
  test_status = DISP_CHANGE_SUCCESSFUL;
  apply_status = DISP_CHANGE_BADMODE;
  assert(control.SetResolution(1, kSmallWidth, kSmallHeight) == Resolution::kRefused);
  assert(changes.size() == 3 && ended == 0);
  apply_status = DISP_CHANGE_FAILED;
  assert(control.SetResolution(1, kSmallWidth, kSmallHeight) == Resolution::kUnavailable);
  assert(changes.size() == 5 && ended == 1 && test_mode.dmPelsWidth == kWidth);
  assert(control.SetResolution(1, kSmallWidth, kSmallHeight) == Resolution::kStale);
}

void TestTopologyDuringApply() {
  ResetDisplay();
  unsigned topology = 0, ended = 0;
  Controller control([](auto, auto) {}, [&](auto s) { assert(s == 1); ++ended; },
                     [&] { ++topology; });
  assert(control.Start(1, 7, L"source", L"target"));
  after_change = [&] {
    if (test_mode.dmPelsWidth == kSmallWidth) {
      DisplayEvent(control);  // Synchronous, geometry already updated.
      DeviceEvent(control, GUID{});  // An unrelated USB etc. notification.
      assert(ended == 0 && topology == 0);
      DeviceEvent(control, screen_displays::kMonitorInterface);
      assert(ended == 0 && topology == 0);  // Must not close/restore reentrantly.
    } else {
      DisplayEvent(control, kWidth, kHeight);
    }
  };
  assert(control.SetResolution(1, kSmallWidth, kSmallHeight) == Resolution::kUnavailable);
  assert(ended == 1 && topology == 1 && changes.size() == 3);
  assert(test_mode.dmPelsWidth == kWidth);
}

void TestUnexpectedLayoutAndExternalChanges() {
  for (int scenario = 0; scenario < 5; ++scenario) {
    ResetDisplay();
    unsigned topology = 0, ended = 0;
    Controller control([](auto, auto) {}, [&](auto) { ++ended; }, [&] { ++topology; });
    assert(control.Start(1, 7, L"source", L"target"));
    assert(control.SetResolution(1, kSmallWidth, kSmallHeight) == Resolution::kOk);
    switch (scenario) {
      case 0: ++target_id; break;  // Same names, different DisplayConfig route.
      case 1: test_mode.dmDisplayFrequency = 59; break;
      case 2: ++test_mode.dmDisplayOrientation; break;
      case 3: clone = true; break;
      case 4: target_name = L"replacement"; break;
    }
    DisplayEvent(control);  // Same message payload cannot mask any of these.
    assert(ended == 1 && topology == 1 && changes.size() == 2);
    assert(test_mode.dmPelsWidth == kSmallWidth);
  }
  ResetDisplay();
  unsigned topology = 0, ended = 0;
  Controller control([](auto, auto) {}, [&](auto) { ++ended; }, [&] { ++topology; });
  assert(control.Start(1, 7, L"source", L"target"));
  after_change = [&] {
    // Same target mode and timestamp, but another active path changed.
    if (test_mode.dmPelsWidth == kSmallWidth) {
      second_display = true;
      other_test_bounds = {-1920, 0, 0, kHeight};
      other_mode.dmPosition.x = -1920;
      ::UnionRect(&test_desktop, &test_bounds, &other_test_bounds);
      DisplayEvent(control);
    }
  };
  assert(control.SetResolution(1, kSmallWidth, kSmallHeight) == Resolution::kUnavailable);
  assert(ended == 1 && topology == 1 && changes.size() == 3);
  assert(test_mode.dmPelsWidth == kWidth && other_mode.dmPosition.x == -1920);
}

void TestLifecycleAndDuplicateNotification() {
  ResetDisplay();
  unsigned topology = 0, ended = 0;
  {
    Controller control([](auto, auto) {}, [&](auto) { ++ended; }, [&] { ++topology; });
    assert(control.Start(1, 7, L"source", L"target"));
    assert(control.SetResolution(1, kSmallWidth, kSmallHeight) == Resolution::kOk);
    DisplayEvent(control);
    assert(topology == 0 && ended == 0);
    DisplayEvent(control);  // An identical second event is not a free pass.
    assert(topology == 1 && ended == 1 && test_mode.dmPelsWidth == kWidth);
    assert(control.Start(2, 7, L"source", L"target"));
    assert(control.SetResolution(2, kSmallWidth, kSmallHeight) == Resolution::kOk);
  }
  assert(changes.size() == 6 && test_mode.dmPelsWidth == kWidth);
  assert(ended == 1);

  ResetDisplay();
  Controller control([](auto, auto) {});
  assert(control.Start(1, 7, L"source", L"target"));
  during_test = [&] { control.Stop(1); };
  assert(control.SetResolution(1, kSmallWidth, kSmallHeight) == Resolution::kUnavailable);
  assert(changes.size() == 1 && changes[0].first == CDS_TEST);
  during_test = nullptr;
  assert(control.Start(2, 7, L"source", L"target"));
  before_change = [&] { control.Stop(2); };
  assert(control.SetResolution(2, kSmallWidth, kSmallHeight) == Resolution::kUnavailable);
  assert(changes.size() == 4 && test_mode.dmPelsWidth == kWidth);
  before_change = nullptr;
  assert(control.Start(3, 7, L"source", L"target"));
  assert(control.SetResolution(3, kSmallWidth, kSmallHeight) == Resolution::kOk);
  test_desktop_lost = true;
  timer(nullptr, WM_TIMER, 1, 0);
  assert(changes.size() == 6 && test_mode.dmPelsWidth == kSmallWidth);
  assert(control.SetResolution(3, kWidth, kHeight) == Resolution::kStale);
}

void TestKeyboardCombinations() {
  using Status = Controller::InputResult;
  ResetDisplay();
  Controller control([](auto, auto) {});
  const std::vector<uint8_t> copy{0x10, 7, 1};
  const auto key = [](uint8_t hid, uint8_t down, uint8_t mods = 0) {
    return std::vector<uint8_t>{0x10, 5, hid, 0, 0, 0, down, mods};
  };
  const auto event = [](size_t index, WORD vk, DWORD flags) {
    assert(index < test_inputs.size());
    assert(test_inputs[index].type == INPUT_KEYBOARD);
    const auto& input = test_inputs[index].ki;
    assert(input.wVk == vk && input.dwFlags == flags &&
           input.dwExtraInfo == 0x4E585343);
  };
  assert(control.Start(1, 7, L"source", L"target"));
  assert(control.Send(1, {0x10, 7, 16}) == Status::kOk);
  assert(control.Send(1, {0x10, 7, 1, 0}) == Status::kOk);
  local_key_down = VK_RCONTROL;
  assert(control.Send(1, copy) == Status::kOk);
  assert(control.Send(1, key(4, 1, 1)) == Status::kOk && test_inputs.empty());
  local_key_down = 'B';
  assert(control.Send(1, copy) == Status::kOk && test_inputs.size() == 4);
  event(0, VK_LCONTROL, 0);
  event(1, 'C', 0);
  event(2, 'C', KEYEVENTF_KEYUP);
  event(3, VK_LCONTROL, KEYEVENTF_KEYUP);
  assert(control.Send(1, {0x10, 7, 15}) == Status::kOk);
  event(4, VK_RIGHT, KEYEVENTF_EXTENDEDKEY);
  event(5, VK_RIGHT, KEYEVENTF_EXTENDEDKEY | KEYEVENTF_KEYUP);
  test_inputs.clear();

  // CTRL is shared by two overlapping key presses. Key-up can omit the bitmap.
  assert(control.Send(1, key(4, 1, 3)) == Status::kOk);
  assert(control.Send(1, key(6, 1, 1)) == Status::kOk);
  assert(control.Send(1, key(4, 0)) == Status::kOk);
  assert(control.Send(1, key(6, 0)) == Status::kOk && test_inputs.size() == 8);
  event(0, VK_LCONTROL, 0);
  event(1, VK_LSHIFT, 0);
  event(2, 'A', 0);
  event(3, 'C', 0);
  event(4, 'A', KEYEVENTF_KEYUP);
  event(5, VK_LSHIFT, KEYEVENTF_KEYUP);
  event(6, 'C', KEYEVENTF_KEYUP);
  event(7, VK_LCONTROL, KEYEVENTF_KEYUP);
  test_inputs.clear();

  assert(control.Send(1, key(0xE4, 1)) == Status::kOk);
  assert(control.Send(1, copy) == Status::kOk);
  assert(control.Send(1, key(4, 1, 1)) == Status::kOk);
  assert(control.Send(1, key(4, 0)) == Status::kOk && test_inputs.size() == 5);
  event(0, VK_RCONTROL, KEYEVENTF_EXTENDEDKEY);
  event(1, 'C', 0);
  event(2, 'C', KEYEVENTF_KEYUP);
  event(3, 'A', 0);
  event(4, 'A', KEYEVENTF_KEYUP);
  assert(control.Send(1, key(0xE4, 0)) == Status::kOk);
  event(5, VK_RCONTROL, KEYEVENTF_EXTENDEDKEY | KEYEVENTF_KEYUP);
  test_inputs.clear();

  assert(control.Send(1, key(4, 1, 1)) == Status::kOk);
  KBDLLHOOKSTRUCT physical{};
  physical.vkCode = VK_LCONTROL;
  keyboard_hook(HC_ACTION, WM_KEYDOWN, reinterpret_cast<LPARAM>(&physical));
  assert(control.Send(1, copy) == Status::kOk && test_inputs.size() == 3);
  event(2, 'A', KEYEVENTF_KEYUP);
  test_ticks += 3001;
  test_inputs.clear();

  inject_prefix = 2;
  assert(control.Send(1, copy) == Status::kUnavailable);
  inject_prefix = 0;
  assert(test_inputs.size() == 4);
  event(0, VK_LCONTROL, 0);
  event(1, 'C', 0);
  event(2, 'C', KEYEVENTF_KEYUP);
  event(3, VK_LCONTROL, KEYEVENTF_KEYUP);
  assert(control.Send(1, copy) == Status::kStale);

  test_inputs.clear();
  assert(control.Start(2, 7, L"source", L"target"));
  assert(control.Send(2, key(4, 1, 1)) == Status::kOk);
  assert(control.Send(2, key(0xE0, 0)) == Status::kOk);
  assert(control.Send(2, key(0xE0, 1)) == Status::kOk);
  assert(control.Send(2, key(4, 0)) == Status::kOk && test_inputs.size() == 3);
  assert(control.Send(2, key(0xE0, 0)) == Status::kOk);
  event(3, VK_LCONTROL, KEYEVENTF_KEYUP);

  test_inputs.clear();
  inject_prefix = 1;
  assert(control.Send(2, key(4, 1, 3)) == Status::kUnavailable);
  inject_prefix = 0;
  assert(test_inputs.size() == 2);
  event(0, VK_LCONTROL, 0);
  event(1, VK_LCONTROL, KEYEVENTF_KEYUP);
  assert(control.Send(2, copy) == Status::kStale);
}

void TestUnicodeText() {
  using Status = Controller::InputResult;
  ResetDisplay();
  Controller control([](auto, auto) {});
  const std::vector<uint8_t> text{0x10, 6, 7, 0, 0xE4, 0xB8, 0xAD,
                                  0xF0, 0x9F, 0x98, 0x80};
  assert(control.Send(1, text) == Status::kStale);
  assert(control.Start(1, 7, L"source", L"target"));
  assert(control.Send(1, {0x10, 6, 0, 0}) == Status::kOk);
  assert(control.Send(1, {0x10, 6, 1, 0, 0xC0}) == Status::kOk);
  assert(control.Send(1, {0x10, 6, 2, 0, 'a'}) == Status::kOk);
  assert(control.Send(1, {0x10, 6, 1, 0, 'a', 'b'}) == Status::kOk);
  std::vector<uint8_t> oversized(4101, 'a');
  oversized[0] = 0x10;
  oversized[1] = 6;
  oversized[2] = 1;
  oversized[3] = 16;
  assert(control.Send(1, oversized) == Status::kOk && test_inputs.empty());

  assert(control.Send(1, text) == Status::kOk && test_inputs.size() == 6);
  const WORD units[]{0x4E2D, 0xD83D, 0xDE00};
  for (size_t i = 0; i < test_inputs.size(); ++i) {
    assert(test_inputs[i].type == INPUT_KEYBOARD);
    const auto& key = test_inputs[i].ki;
    assert(key.wVk == 0 && key.wScan == units[i / 2] &&
           key.dwExtraInfo == 0x4E585343);
    const DWORD flags = KEYEVENTF_UNICODE | (i % 2 ? KEYEVENTF_KEYUP : 0);
    assert(key.dwFlags == flags);
  }
  test_inputs.clear();
  KBDLLHOOKSTRUCT physical{};
  physical.vkCode = 'A';
  keyboard_hook(HC_ACTION, WM_KEYDOWN, reinterpret_cast<LPARAM>(&physical));
  assert(control.Send(1, text) == Status::kOk && test_inputs.empty());
  test_ticks += 3001;
  inject_prefix = 1;
  assert(control.Send(1, text) == Status::kUnavailable);
  inject_prefix = 0;
  assert(test_inputs.size() == 2 && test_inputs.back().ki.wScan == units[0] &&
         test_inputs.back().ki.dwFlags == (KEYEVENTF_UNICODE | KEYEVENTF_KEYUP));
  assert(control.Send(1, text) == Status::kStale);
}

void TestCaptureSessionQuery() {
  using screen_displays::IsCaptureSessionActive;
  const auto previously_freed = freed_session_buffers;
  assert(IsCaptureSessionActive());
  session_state = WTSDisconnected;
  assert(!IsCaptureSessionActive());
  session_state = WTSActive;
  session_state_bytes = 1;
  assert(!IsCaptureSessionActive());
  session_state_bytes = sizeof(session_state);
  session_query_ok = FALSE;
  assert(!IsCaptureSessionActive());
  session_query_ok = TRUE;
  assert(freed_session_buffers == previously_freed + 4);
  session_has_buffer = false;
  assert(!IsCaptureSessionActive());
  assert(freed_session_buffers == previously_freed + 4);
  session_has_buffer = true;
}

void TestSessionDisconnect() {
  ResetDisplay();
  unsigned topology = 0;
  unsigned ended = 0;
  Controller control([](auto, auto) {}, [&](auto) { ++ended; },
                     [&] { ++topology; });
  assert(control.Start(1, 7, L"source", L"target"));
  control.OnTopologyChange(WM_WTSSESSION_CHANGE, WTS_SESSION_REMOTE_CONTROL, 0);
  assert(topology == 0 && ended == 0);
  session_state = WTSDisconnected;
  control.OnTopologyChange(WM_WTSSESSION_CHANGE, WTS_REMOTE_DISCONNECT, 0);
  assert(topology == 1 && ended == 1);
  assert(control.Send(1, kKeyDown) == Controller::InputResult::kStale);
  const auto closed = closed_input_desktops;
  assert(!control.Start(2, 7, L"source", L"target"));
  assert(closed_input_desktops == closed);

  session_state = WTSActive;
  control.OnTopologyChange(WM_WTSSESSION_CHANGE, WTS_REMOTE_CONNECT, 0);
  assert(topology == 2 && ended == 1);
  assert(control.Send(1, kKeyDown) == Controller::InputResult::kStale);
  assert(control.Start(3, 7, L"source", L"target"));
}

void TestDesktopAvailability() {
  ResetDisplay();
  Controller control([](auto, auto) {}, [](auto) {}, [] {});
  test_input_desktop = L"Winlogon";
  test_thread_desktop = L"Winlogon";
  assert(!control.Start(1, 7, L"source", L"target"));
  test_thread_desktop = L"Default";
  const auto closed = closed_input_desktops;
  assert(!control.Start(2, 7, L"source", L"target"));
  assert(closed_input_desktops == closed + 1);
  test_input_desktop = L"Default";
  desktop_query_ok = false;
  assert(!control.Start(3, 7, L"source", L"target"));
  desktop_query_ok = true;
  assert(control.Start(4, 7, L"source", L"target"));
  session_state = WTSDisconnected;
  assert(control.Send(4, kKeyDown) == Controller::InputResult::kUnavailable);
  assert(control.Send(4, kKeyDown) == Controller::InputResult::kStale);
  session_state = WTSActive;
}

void TestActiveRdpInput() {
  using Controller = screen_control::Controller;
  using Status = Controller::InputResult;
  std::vector<std::pair<int64_t, bool>> yields;
  std::vector<int64_t> ended;
  Controller control(
      [&](auto id, auto active) { yields.emplace_back(id, active); },
      [&](auto id) { ended.push_back(id); });
  remote_session = true;
  const auto target = L"rdp:" + std::to_wstring(reinterpret_cast<UINT_PTR>(test_monitor)) +
                      L":-100:0:0:100";
  assert(!control.Start(1, 7, L"source", L"target"));
  assert(!control.Start(2, 7, L"other-source", target));
  assert(control.Start(3, 7, L"source", target));
  test_inputs.clear();
  assert(control.Send(3, Pointer(1, 7, 0.0f, 1.0f)) == Status::kOk);
  assert(test_inputs.size() == 1 && test_inputs.back().mi.dx == 109 &&
         test_inputs.back().mi.dy == 65208);
  const std::vector<uint8_t> key{16, 5, 4, 0, 0, 0, 1, 0};
  assert(control.Send(3, key) == Status::kOk);
  assert(test_inputs.size() == 2 && test_inputs.back().type == INPUT_KEYBOARD);
  assert(control.SetResolution(3, 800, 600) == Controller::ResolutionResult::kRefused);
  KBDLLHOOKSTRUCT local{};
  local.vkCode = 'C';
  keyboard_hook(HC_ACTION, WM_KEYDOWN, reinterpret_cast<LPARAM>(&local));
  timer(nullptr, WM_TIMER, 1, 0);
  assert((yields == std::vector<std::pair<int64_t, bool>>{{3, true}}));
  const auto count = test_inputs.size();
  assert(control.Send(3, Pointer(1, 7, 0.0f, 1.0f)) == Status::kOk);
  assert(test_inputs.size() == count);
  session_state = WTSDisconnected;
  timer(nullptr, WM_TIMER, 1, 0);
  assert(ended == std::vector<int64_t>{3});
  assert(control.Send(3, key) == Status::kStale);
  assert(!control.Start(4, 7, L"source", target));
  session_state = WTSActive;
  test_bounds.right = -1;
  assert(!control.Start(5, 7, L"source", target));
  test_bounds.right = 0;
  assert(control.Start(6, 8, L"source", target));
  remote_session = false;
  assert(control.Send(6, key) == Status::kUnavailable);
  test_inputs.clear();
}

int main() {
  TestActiveRdpInput();
  TestInput();
  TestCaptureSessionQuery();
  TestSessionDisconnect();
  TestDesktopAvailability();
  TestKeyboardCombinations();
  TestUnicodeText();
  TestResolutionAndRestore();
  TestRefusalsAndDriverFailures();
  TestTopologyDuringApply();
  TestUnexpectedLayoutAndExternalChanges();
  TestLifecycleAndDuplicateNotification();
  std::puts("Native controller checks passed (mock Win32 I/O)");
}
