#undef NDEBUG
#include <cassert>
#include <limits>

#include "lease.h"

namespace {
using virtual_display::Device;
using virtual_display::LeaseResult;
using virtual_display::RunLease;

struct Fixture {
  std::optional<Device> device = Device{17, true, false};
  uint64_t ticks = 0;
  uint64_t start_at = 300;
  uint64_t disconnect_at = std::numeric_limits<uint64_t>::max();
  uint64_t stop_at = std::numeric_limits<uint64_t>::max();
  uint64_t replace_at = std::numeric_limits<uint64_t>::max();
  bool enable_ok = true;
  bool disable_ok = true;
  int enables = 0;
  int disables = 0;
  int starts = 0;

  std::optional<Device> Read() {
    if (ticks >= replace_at) return Device{18, false, true};
    if (device && !device->disabled && ticks >= start_at) device->started = true;
    return device;
  }
  bool SessionActive() const { return ticks < disconnect_at; }
  bool Wait(uint32_t milliseconds) {
    ticks += milliseconds;
    return ticks < stop_at;
  }
  uint64_t Now() const { return ticks; }
  bool Enable(uint32_t node) {
    assert(node == 17);
    ++enables;
    if (enable_ok) device->disabled = false;
    return enable_ok;
  }
  bool Disable(uint32_t node) {
    assert(node == 17);
    ++disables;
    if (disable_ok) device = Device{node, true, false};
    return disable_ok;
  }
  void Started() { ++starts; }
};
}  // namespace

int main() {
  Fixture success;
  assert(RunLease(success, 1) == LeaseResult::kRestored);
  assert(success.enables == 1 && success.starts == 1 && success.disables == 1);
  assert(success.ticks == 1000 && success.device->disabled);

  Fixture wrong_device;
  assert(RunLease(wrong_device, 1, 18) == LeaseResult::kUnavailable);
  assert(wrong_device.enables == 0 && wrong_device.disables == 0);

  Fixture enabled;
  enabled.device->disabled = false;
  assert(RunLease(enabled, 1) == LeaseResult::kUnavailable);
  assert(enabled.enables == 0 && enabled.disables == 0);

  Fixture absent;
  absent.device.reset();
  assert(RunLease(absent, 1) == LeaseResult::kUnavailable);
  assert(absent.enables == 0 && absent.disables == 0);

  Fixture inactive;
  inactive.disconnect_at = 0;
  assert(RunLease(inactive, 1) == LeaseResult::kUnavailable);
  assert(inactive.enables == 0);

  Fixture driver_rejected;
  driver_rejected.enable_ok = false;
  assert(RunLease(driver_rejected, 1) == LeaseResult::kEnableFailed);
  assert(driver_rejected.enables == 1 && driver_rejected.disables == 0);

  Fixture hung;
  hung.start_at = 6000;
  assert(RunLease(hung, 10) == LeaseResult::kStartFailed);
  assert(hung.ticks == 5000 && hung.starts == 0 && hung.disables == 1);

  Fixture disconnected;
  disconnected.disconnect_at = 500;
  assert(RunLease(disconnected, 10) == LeaseResult::kRestored);
  assert(disconnected.ticks == 500 && disconnected.disables == 1);

  Fixture cancelled;
  cancelled.stop_at = 700;
  assert(RunLease(cancelled, 10) == LeaseResult::kRestored);
  assert(cancelled.ticks == 700 && cancelled.disables == 1);

  Fixture replaced;
  replaced.replace_at = 600;
  assert(RunLease(replaced, 10) == LeaseResult::kRestoreFailed);
  assert(replaced.disables == 0);

  Fixture restore_rejected;
  restore_rejected.disable_ok = false;
  assert(RunLease(restore_rejected, 1) == LeaseResult::kRestoreFailed);
  assert(restore_rejected.disables == 1);
}
