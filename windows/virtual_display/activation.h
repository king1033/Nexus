#ifndef NEXUS_VIRTUAL_DISPLAY_ACTIVATION_H_
#define NEXUS_VIRTUAL_DISPLAY_ACTIVATION_H_

#include <windows.h>
#include <sddl.h>

#include <string>
#include <vector>

namespace virtual_display {

inline std::wstring CurrentUserSid() {
  HANDLE token = nullptr;
  if (!::OpenProcessToken(::GetCurrentProcess(), TOKEN_QUERY, &token)) return {};
  DWORD bytes = 0;
  ::GetTokenInformation(token, TokenUser, nullptr, 0, &bytes);
  std::vector<BYTE> data(bytes);
  const bool ok = bytes && ::GetTokenInformation(token, TokenUser, data.data(), bytes, &bytes);
  ::CloseHandle(token);
  if (!ok) return {};
  LPWSTR sid = nullptr;
  if (!::ConvertSidToStringSidW(reinterpret_cast<const TOKEN_USER*>(data.data())->User.Sid,
                               &sid)) return {};
  std::wstring result(sid);
  ::LocalFree(sid);
  return result;
}

inline std::wstring ActivationName(const std::wstring& sid) {
  return L"Local\\NexusVirtualDisplayArm-" + sid;
}

inline HANDLE CreateActivation(const std::wstring& name, const std::wstring& sid) {
  if (name.empty() || sid.empty()) return nullptr;
  // Same Windows user: signal only. A medium label permits the ordinary
  // desktop client to signal the event created by the elevated tool.
  const auto sddl = L"D:P(A;;GA;;;SY)(A;;GA;;;BA)(A;;0x0002;;;" + sid +
                    L")S:(ML;;NW;;;ME)";
  PSECURITY_DESCRIPTOR descriptor = nullptr;
  if (!::ConvertStringSecurityDescriptorToSecurityDescriptorW(
          sddl.c_str(), SDDL_REVISION_1, &descriptor, nullptr)) return nullptr;
  SECURITY_ATTRIBUTES attributes{sizeof(SECURITY_ATTRIBUTES), descriptor, FALSE};
  const HANDLE event = ::CreateEventW(&attributes, FALSE, FALSE, name.c_str());
  const DWORD error = ::GetLastError();
  ::LocalFree(descriptor);
  if (event && error == ERROR_ALREADY_EXISTS) {
    ::CloseHandle(event);
    return nullptr;
  }
  return event;
}

template <typename SessionActive>
bool WaitForActivationSignal(HANDLE activation, HANDLE cancel, DWORD timeout,
                             SessionActive session_active) {
  const HANDLE events[]{cancel, activation};
  const auto begins = ::GetTickCount64();
  while (session_active()) {
    const auto elapsed = ::GetTickCount64() - begins;
    if (elapsed >= timeout) return false;
    const auto remaining = static_cast<DWORD>(timeout - elapsed);
    const auto wait = remaining < 100 ? remaining : 100;
    const auto result = ::WaitForMultipleObjects(2, events, FALSE, wait);
    if (result != WAIT_TIMEOUT) {
      return result == WAIT_OBJECT_0 + 1 &&
             ::GetTickCount64() - begins < timeout && session_active();
    }
  }
  return false;
}

inline bool SignalActivation(const std::wstring& name) {
  const HANDLE event = ::OpenEventW(EVENT_MODIFY_STATE, FALSE, name.c_str());
  if (!event) return false;
  const bool signaled = ::SetEvent(event) != FALSE;
  ::CloseHandle(event);
  return signaled;
}

}  // namespace virtual_display

#endif  // NEXUS_VIRTUAL_DISPLAY_ACTIVATION_H_
