#undef NDEBUG
#include <cassert>

#include "activation.h"

int main() {
  using namespace virtual_display;
  const auto sid = CurrentUserSid();
  assert(!sid.empty());
  const auto name = ActivationName(sid) + L"-test-" +
                    std::to_wstring(::GetCurrentProcessId());
  assert(!SignalActivation(name));
  const HANDLE event = CreateActivation(name, sid);
  assert(event);
  assert(!CreateActivation(name, sid));
  const HANDLE cancel = ::CreateEventW(nullptr, TRUE, FALSE, nullptr);
  assert(cancel);
  const auto active = [] { return true; };
  assert(!WaitForActivationSignal(event, cancel, 20, active));
  assert(SignalActivation(name));
  assert(!WaitForActivationSignal(event, cancel, 1000, [] { return false; }));
  assert(WaitForActivationSignal(event, cancel, 1000, active));
  assert(::WaitForSingleObject(event, 0) == WAIT_TIMEOUT);
  assert(SignalActivation(name));
  assert(::SetEvent(cancel));
  assert(!WaitForActivationSignal(event, cancel, 1000, active));
  ::CloseHandle(cancel);
  ::CloseHandle(event);
  assert(!SignalActivation(name));
}
