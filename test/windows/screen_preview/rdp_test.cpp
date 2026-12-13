#undef NDEBUG
#include <windows.h>
#include <wtsapi32.h>

#include <cassert>
#include <cstring>

namespace {
WTS_CONNECTSTATE_CLASS test_wts_state = WTSActive;
bool remote = true;
bool overlapping = false;
bool fail_copy = false;
bool disconnect_during_copy = false;
unsigned copies = 0;
const HMONITOR test_monitor = reinterpret_cast<HMONITOR>(1);
const HMONITOR second = reinterpret_cast<HMONITOR>(2);
RECT test_bounds{-640, 0, 0, 360};

int FakeMetric(int index) {
  assert(index == SM_REMOTESESSION);
  return remote;
}
BOOL FakeSessionInfo(HANDLE, DWORD, WTS_INFO_CLASS info, LPWSTR* data,
                     DWORD* bytes) {
  assert(info == WTSConnectState);
  *data = reinterpret_cast<LPWSTR>(&test_wts_state);
  *bytes = sizeof(test_wts_state);
  return TRUE;
}
void FakeFree(void* data) { assert(data == &test_wts_state); }
HDESK FakeThreadDesktop(DWORD) { return reinterpret_cast<HDESK>(1); }
HDESK FakeInputDesktop(DWORD, BOOL, ACCESS_MASK) { return FakeThreadDesktop(0); }
BOOL FakeDesktopName(HANDLE, int, void* data, DWORD size, LPDWORD needed) {
  assert(size >= sizeof(L"Default"));
  std::memcpy(data, L"Default", sizeof(L"Default"));
  *needed = sizeof(L"Default");
  return TRUE;
}
BOOL FakeCloseDesktop(HDESK) { return TRUE; }
BOOL FakeEnumerate(HDC, const RECT*, MONITORENUMPROC collect, LPARAM arg) {
  return collect(test_monitor, nullptr, nullptr, arg) &&
         (!overlapping || collect(second, nullptr, nullptr, arg));
}
BOOL FakeMonitorInfo(HMONITOR handle, MONITORINFOEXW* info) {
  info->rcMonitor = test_bounds;
  wcscpy_s(info->szDevice, handle == test_monitor ? L"rdp-one" : L"rdp-two");
  return TRUE;
}
HDC FakeGetDC(HWND) { return reinterpret_cast<HDC>(1); }
int FakeReleaseDC(HWND, HDC dc) { return dc == FakeGetDC(nullptr); }
BOOL FakeStretchBlt(HDC dest, int x, int y, int width, int height, HDC source,
                    int left, int top, int source_width, int source_height,
                    DWORD op) {
  assert(source == FakeGetDC(nullptr));
  assert(left == test_bounds.left && top == test_bounds.top &&
         source_width == test_bounds.right - test_bounds.left &&
         source_height == test_bounds.bottom - test_bounds.top && op == (SRCCOPY | CAPTUREBLT));
  assert(x == 0 && y == 0 && width == 640 && height == 360);
  ++copies;
  if (disconnect_during_copy) test_wts_state = WTSDisconnected;
  return !fail_copy && ::PatBlt(dest, x, y, width, height, WHITENESS);
}
BOOL FakeBitBlt(HDC dest, int x, int y, int width, int height, HDC source,
                int left, int top, DWORD op) {
  return FakeStretchBlt(dest, x, y, width, height, source, left, top, width,
                        height, op);
}
}  // namespace

#define GetSystemMetrics FakeMetric
#define WTSQuerySessionInformationW FakeSessionInfo
#define WTSFreeMemory FakeFree
#define GetThreadDesktop FakeThreadDesktop
#define OpenInputDesktop FakeInputDesktop
#define GetUserObjectInformationW FakeDesktopName
#define CloseDesktop FakeCloseDesktop
#define EnumDisplayMonitors FakeEnumerate
#define GetMonitorInfoW FakeMonitorInfo
#define GetDC FakeGetDC
#define ReleaseDC FakeReleaseDC
#define StretchBlt FakeStretchBlt
#define BitBlt FakeBitBlt
#include "../../../windows/screen_preview/dxgi_capture.cpp"

int main() {
  using screen_displays::ReadRdpDisplays;
  using screen_preview::Capture;
  const auto displays = ReadRdpDisplays();
  assert(displays.size() == 1);
  const auto& display = displays.front();
  Capture rejected;
  assert(FAILED(rejected.Open(display.source.c_str(), L"wrong")));
  Capture capture;
  assert(SUCCEEDED(capture.Open(display.source.c_str(), display.target.c_str())));
  std::vector<uint8_t> frame;
  assert(SUCCEEDED(capture.Read(frame)));
  assert(frame.size() == capture.size().nv12_bytes());
  assert(frame.front() == 235 && frame.back() == 128 && copies == 1);

  fail_copy = true;
  assert(FAILED(capture.Read(frame)) && frame.empty());
  fail_copy = false;
  overlapping = true;
  assert(ReadRdpDisplays().empty() && !capture.IsBound());
  overlapping = false;
  ++test_bounds.left;
  assert(!capture.IsBound());
  --test_bounds.left;
  remote = false;
  assert(ReadRdpDisplays().empty() && !capture.IsBound());
  remote = true;
  disconnect_during_copy = true;
  assert(FAILED(capture.Read(frame)) && frame.empty());
  assert(ReadRdpDisplays().empty() && !capture.IsBound());
}
