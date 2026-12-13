#include <windows.h>
#include <cfg.h>
#include <cfgmgr32.h>
#include <initguid.h>
#include <devguid.h>
#include <devpkey.h>

#include <array>
#include <cstdio>
#include <cwchar>
#include <string_view>

#include "activation.h"
#include "lease.h"
#include "screen_session_win32.h"

namespace {

HANDLE stop_event = nullptr;
HANDLE restored_event = nullptr;

void StopAndWaitForRestore() {
  ::SetEvent(stop_event);
  ::WaitForSingleObject(restored_event, 3500);
}

LRESULT CALLBACK SessionWindowProc(HWND window, UINT message, WPARAM wparam,
                                   LPARAM lparam) {
  switch (message) {
    case WM_QUERYENDSESSION:
      return TRUE;
    case WM_ENDSESSION:
      if (wparam) StopAndWaitForRestore();
      return 0;
    default:
      return ::DefWindowProcW(window, message, wparam, lparam);
  }
}

DWORD WINAPI WatchSessionEnd(void* ready_event) {
  const HINSTANCE module = ::GetModuleHandleW(nullptr);
  constexpr wchar_t window_class[] = L"NexusVirtualDisplaySessionEnd";
  WNDCLASSW registration{};
  registration.lpfnWndProc = SessionWindowProc;
  registration.hInstance = module;
  registration.lpszClassName = window_class;
  if (!::RegisterClassW(&registration)) return 1;

  // Session-end messages are sent to top-level windows. Keep this one hidden.
  if (!::CreateWindowExW(0, window_class, L"", WS_POPUP, 0, 0, 0, 0,
                         nullptr, nullptr, module, nullptr)) {
    return 1;
  }
  ::SetEvent(ready_event);
  MSG message{};
  while (::GetMessageW(&message, nullptr, 0, 0) > 0) {
    ::DispatchMessageW(&message);
  }
  return 0;
}

bool StartSessionEndWatcher() {
  HANDLE ready = ::CreateEventW(nullptr, TRUE, FALSE, nullptr);
  if (!ready) return false;
  HANDLE thread = ::CreateThread(nullptr, 0, WatchSessionEnd, ready, 0, nullptr);
  if (!thread) {
    ::CloseHandle(ready);
    return false;
  }
  const HANDLE startup[] = {ready, thread};
  const DWORD wait = ::WaitForMultipleObjects(2, startup, FALSE, 5000);
  ::CloseHandle(thread);
  // If startup is still in flight, leave the event valid until process exit.
  if (wait == WAIT_OBJECT_0 || wait == WAIT_OBJECT_0 + 1) ::CloseHandle(ready);
  return wait == WAIT_OBJECT_0;
}

BOOL WINAPI OnConsoleControl(DWORD event) {
  switch (event) {
    case CTRL_C_EVENT:
    case CTRL_BREAK_EVENT:
      ::SetEvent(stop_event);
      return TRUE;
    case CTRL_CLOSE_EVENT:
      StopAndWaitForRestore();
      return TRUE;
    default:
      return FALSE;
  }
}

bool Elevated() {
  HANDLE token = nullptr;
  if (!::OpenProcessToken(::GetCurrentProcess(), TOKEN_QUERY, &token)) {
    return false;
  }
  TOKEN_ELEVATION elevation{};
  DWORD size = 0;
  const BOOL ok = ::GetTokenInformation(token, TokenElevation, &elevation,
                                         sizeof(elevation), &size);
  ::CloseHandle(token);
  return ok && elevation.TokenIsElevated;
}

bool Same(std::wstring_view actual, std::wstring_view expected) {
  return actual.size() == expected.size() &&
         ::CompareStringOrdinal(actual.data(), static_cast<int>(actual.size()),
                                expected.data(), static_cast<int>(expected.size()),
                                TRUE) == CSTR_EQUAL;
}

bool IsMttDisplay(DEVINST node) {
  GUID device_class{};
  ULONG bytes = sizeof(device_class);
  DEVPROPTYPE type = 0;
  if (::CM_Get_DevNode_PropertyW(node, &DEVPKEY_Device_ClassGuid, &type,
                                reinterpret_cast<PBYTE>(&device_class), &bytes,
                                0) != CR_SUCCESS ||
      type != DEVPROP_TYPE_GUID || bytes != sizeof(device_class) ||
      !::IsEqualGUID(device_class, GUID_DEVCLASS_DISPLAY)) {
    return false;
  }

  std::array<wchar_t, 2048> ids{};
  bytes = sizeof(ids);
  if (::CM_Get_DevNode_PropertyW(node, &DEVPKEY_Device_HardwareIds, &type,
                                reinterpret_cast<PBYTE>(ids.data()), &bytes,
                                0) != CR_SUCCESS ||
      type != DEVPROP_TYPE_STRING_LIST || bytes > sizeof(ids) ||
      bytes % sizeof(wchar_t) != 0) {
    return false;
  }
  std::wstring_view remaining(ids.data(), bytes / sizeof(wchar_t));
  if (remaining.size() < 2 || remaining.back() != L'\0' ||
      remaining[remaining.size() - 2] != L'\0') {
    return false;
  }
  while (!remaining.empty() && remaining.front() != L'\0') {
    const auto end = remaining.find(L'\0');
    if (Same(remaining.substr(0, end), L"Root\\MttVDD")) return true;
    remaining.remove_prefix(end + 1);
  }
  return false;
}

class WindowsDevice {
 public:
  WindowsDevice(wchar_t* instance, DWORD session)
      : instance_(instance), session_(session) {}

  std::optional<virtual_display::Device> Read() {
    DEVINST node = 0;
    ULONG status = 0, problem = 0;
    if (::CM_Locate_DevNodeW(&node, instance_, CM_LOCATE_DEVNODE_NORMAL) !=
            CR_SUCCESS ||
        !IsMttDisplay(node) ||
        ::CM_Get_DevNode_Status(&status, &problem, node, 0) != CR_SUCCESS) {
      return std::nullopt;
    }
    return virtual_display::Device{node, problem == CM_PROB_DISABLED,
                                  (status & DN_STARTED) != 0};
  }

  bool SessionActive() const {
    return ::WTSGetActiveConsoleSessionId() == session_ &&
           screen_displays::IsSharingDesktopActive();
  }

  bool Enable(uint32_t node) {
    return Report(L"Enable", ::CM_Enable_DevNode(node, 0));
  }

  bool Disable(uint32_t node) {
    return Report(L"Disable", ::CM_Disable_DevNode(
                                  node, CM_DISABLE_UI_NOT_OK | CM_DISABLE_PERSIST));
  }

  uint64_t Now() const { return ::GetTickCount64(); }
  bool Wait(DWORD milliseconds) const {
    return ::WaitForSingleObject(stop_event, milliseconds) == WAIT_TIMEOUT;
  }
  void Started() const {
    std::puts("Virtual display started. Press Ctrl+C to end the lease.");
    std::fflush(stdout);
  }

 private:
  bool Report(const wchar_t* operation, CONFIGRET status) const {
    if (status == CR_SUCCESS) return true;
    std::fwprintf(stderr, L"%ls failed for %ls (CONFIGRET 0x%lX).\n",
                  operation, instance_, status);
    return false;
  }

  wchar_t* instance_;
  DWORD session_;
};

std::optional<uint32_t> WaitForActivation(WindowsDevice& device) {
  const auto candidate = device.Read();
  if (!candidate || !candidate->disabled || candidate->started) return std::nullopt;
  const auto sid = virtual_display::CurrentUserSid();
  const HANDLE activation = virtual_display::CreateActivation(
      virtual_display::ActivationName(sid), sid);
  if (!activation) return std::nullopt;
  std::puts("For 60 seconds, the same Windows user can request this lease from Nexus.");
  std::fflush(stdout);
  const bool activated = virtual_display::WaitForActivationSignal(
      activation, stop_event, 60000, [&device] { return device.SessionActive(); });
  ::CloseHandle(activation);
  if (!activated || !device.SessionActive() || !device.Wait(0)) return std::nullopt;
  const auto confirm_by = device.Now() + 30000;
  const int answer = ::MessageBoxW(
      nullptr,
      L"Nexus requests the virtual display lease you prepared.\n\n"
      L"Enable the selected device for the duration entered in this console? "
      L"Confirm within 30 seconds.",
      L"Nexus Virtual Display (Administrator)",
      MB_YESNO | MB_DEFBUTTON2 | MB_ICONQUESTION | MB_SETFOREGROUND | MB_TOPMOST);
  if (answer != IDYES || device.Now() >= confirm_by) return std::nullopt;
  return candidate->node;
}

void Usage() {
  std::puts("nexus-virtual-display lease <device-instance-id> <seconds: 1-3600>\n"
            "nexus-virtual-display arm <device-instance-id> <seconds: 1-3600>\n"
            "Arm waits up to 60 seconds for a request from the same user in Nexus,\n"
            "then requires confirmation in this administrator tool.\n"
            "Uses an installed, disabled Root\\MttVDD display in the active "
            "local console. Run from an elevated Windows console for a dedicated "
            "device. The lease leaves the device disabled across reboot.");
}

std::optional<uint32_t> Seconds(std::wstring_view argument) {
  uint32_t result = 0;
  if (argument.empty() || argument.size() > 4) return std::nullopt;
  for (const auto c : argument) {
    if (c < L'0' || c > L'9') return std::nullopt;
    result = result * 10 + static_cast<uint32_t>(c - L'0');
  }
  return result > 0 && result <= 3600 ? std::optional{result} : std::nullopt;
}

}  // namespace

int wmain(int argc, wchar_t** argv) {
  if (argc == 2 && std::wstring_view(argv[1]) == L"--help") {
    Usage();
    return 0;
  }
  const auto seconds = argc == 4 ? Seconds(argv[3]) : std::nullopt;
  const std::wstring_view command = argc > 1 ? argv[1] : L"";
  if (!seconds || (command != L"lease" && command != L"arm") || !*argv[2] ||
      std::wcslen(argv[2]) >= MAX_DEVICE_ID_LEN) {
    Usage();
    return 2;
  }

  DWORD console_mode = 0, session = 0;
  if (!Elevated() ||
      !::GetConsoleMode(::GetStdHandle(STD_INPUT_HANDLE), &console_mode) ||
      !::ProcessIdToSessionId(::GetCurrentProcessId(), &session) || !session) {
    std::fputs("An elevated local Windows console is required.\n", stderr);
    return 3;
  }
  WindowsDevice device(argv[2], session);
  if (!device.SessionActive()) {
    std::fputs("The local console session must be active and unlocked.\n", stderr);
    return 3;
  }

  // Keep the lease handles alive for console and session-end callbacks until
  // process exit. A machine-wide mutex serializes concurrent helpers.
  HANDLE lock = ::CreateMutexW(nullptr, TRUE, L"Global\\NexusVirtualDisplayLease");
  if (!lock || ::GetLastError() == ERROR_ALREADY_EXISTS) {
    std::fputs("Cannot acquire the virtual display lease.\n", stderr);
    return 4;
  }
  stop_event = ::CreateEventW(nullptr, TRUE, FALSE, nullptr);
  restored_event = ::CreateEventW(nullptr, TRUE, FALSE, nullptr);
  if (!stop_event || !restored_event ||
      !::SetConsoleCtrlHandler(OnConsoleControl, TRUE) ||
      !StartSessionEndWatcher()) {
    std::fputs("Cannot register virtual display cleanup.\n", stderr);
    return 4;
  }
  std::optional<uint32_t> armed_node;
  if (command == L"arm") {
    armed_node = WaitForActivation(device);
    if (!armed_node) {
      ::SetEvent(restored_event);
      std::fputs("No activation accepted. Check the device and console, then try again.\n",
                 stderr);
      return 9;
    }
  }
  const auto result = virtual_display::RunLease(device, *seconds, armed_node);
  ::SetEvent(restored_event);
  switch (result) {
    case virtual_display::LeaseResult::kRestored:
      std::puts("The virtual display lease ended. The device is disabled.");
      return 0;
    case virtual_display::LeaseResult::kUnavailable:
      std::fputs("A matching installed, disabled display and an active console are required.\n", stderr);
      return 5;
    case virtual_display::LeaseResult::kEnableFailed:
      return 6;
    case virtual_display::LeaseResult::kStartFailed:
      std::fputs("The device did not start during the lease. It is disabled.\n", stderr);
      return 7;
    case virtual_display::LeaseResult::kRestoreFailed:
      std::fwprintf(stderr, L"Could not confirm the device is disabled: %ls. Check Device Manager.\n", argv[2]);
      return 8;
  }
  return 8;
}
