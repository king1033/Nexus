#ifndef RUNNER_SCREEN_SESSION_WIN32_H_
#define RUNNER_SCREEN_SESSION_WIN32_H_

#include <windows.h>
#include <wtsapi32.h>

#include <cstring>

namespace screen_displays {

inline bool IsCaptureSessionActive() {
  LPWSTR buffer = nullptr;
  DWORD bytes = 0;
  const BOOL queried = ::WTSQuerySessionInformationW(
      WTS_CURRENT_SERVER_HANDLE, WTS_CURRENT_SESSION, WTSConnectState,
      &buffer, &bytes);
  auto state = WTSDown;
  if (queried && buffer && bytes == sizeof(state)) {
    std::memcpy(&state, buffer, sizeof(state));
  }
  if (buffer) ::WTSFreeMemory(buffer);
  return state == WTSActive;
}

inline bool IsDefaultDesktop(HDESK desktop) {
  constexpr wchar_t kDefault[] = L"Default";
  constexpr int kLength = sizeof(kDefault) / sizeof(wchar_t) - 1;
  wchar_t name[kLength + 1]{};
  DWORD bytes = 0;
  return desktop &&
         ::GetUserObjectInformationW(desktop, UOI_NAME, name, sizeof(name),
                                     &bytes) &&
         bytes == sizeof(name) && name[kLength] == L'\0' &&
         ::CompareStringOrdinal(name, kLength, kDefault, kLength, TRUE) ==
             CSTR_EQUAL;
}

inline bool IsSharingDesktopActive() {
  // A disconnected session may still expose its future input desktop.
  if (!IsCaptureSessionActive() ||
      !IsDefaultDesktop(::GetThreadDesktop(::GetCurrentThreadId()))) {
    return false;
  }
  const HDESK input = ::OpenInputDesktop(0, FALSE, DESKTOP_READOBJECTS);
  if (!input) return false;
  const bool active = IsDefaultDesktop(input);
  ::CloseDesktop(input);
  return active;
}

inline bool IsCaptureSessionChange(UINT message, WPARAM event) {
  if (message != WM_WTSSESSION_CHANGE) return false;
  switch (event) {
    case WTS_CONSOLE_CONNECT:
    case WTS_CONSOLE_DISCONNECT:
    case WTS_REMOTE_CONNECT:
    case WTS_REMOTE_DISCONNECT:
    case WTS_SESSION_LOGON:
    case WTS_SESSION_LOGOFF:
    case WTS_SESSION_LOCK:
    case WTS_SESSION_UNLOCK:
      return true;
    default:
      return false;
  }
}

}  // namespace screen_displays

#endif  // RUNNER_SCREEN_SESSION_WIN32_H_
