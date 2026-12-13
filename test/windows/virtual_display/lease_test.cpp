#undef NDEBUG
#include <cassert>
#include <limits>

#include "automatic_lease.h"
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

using virtual_display::AutomaticLease;
using virtual_display::AutomaticLeaseState;
using virtual_display::DedicatedDevice;

struct DedicatedFixture {
  std::optional<DedicatedDevice> device = DedicatedDevice{{17, true, false}, L"dedicated"};
  std::optional<std::wstring> record;
  uint64_t ticks = 0;
  bool owner_alive = true;
  bool headless = true;
  bool record_readable = true;
  bool record_writable = true;
  bool cancel_during_save = false;
  bool enable_ok = true;
  bool disable_ok = true;
  int enables = 0;
  int disables = 0;

  bool OwnerActive(uint64_t owner) const { return owner == 1 && owner_alive; }
  bool CanAcquire(uint64_t owner) const { return owner == 1 && headless; }
  uint64_t Now() const { return ticks; }
  std::optional<DedicatedDevice> ReadDedicated() const { return device; }
  bool ReadOwnership(std::optional<std::wstring>& value) const {
    if (!record_readable) return false;
    value = record;
    return true;
  }
  bool SaveOwnership(const std::wstring& identity) {
    assert(!record);
    if (!record_writable) return false;
    record = identity;
    if (cancel_during_save) owner_alive = false;
    return true;
  }
  bool ClearOwnership() {
    if (!record_writable) return false;
    record.reset();
    return true;
  }
  bool Enable(const DedicatedDevice& target) {
    assert(record == target.identity && target.identity == device->identity);
    assert(target.device.node == device->device.node);
    ++enables;
    device->device.disabled = false;
    return enable_ok;
  }
  bool Disable(const DedicatedDevice& target) {
    assert(record == target.identity && target.identity == device->identity);
    assert(target.device.node == device->device.node);
    ++disables;
    if (!disable_ok) return false;
    device->device = {target.device.node, true, false};
    return true;
  }
};

void TestAutomaticLease() {
  using State = AutomaticLeaseState;
  DedicatedFixture ordinary;
  AutomaticLease lease(ordinary);
  assert(!lease.Acquire(1));  // No new lease before startup recovery.
  assert(lease.Recover());
  ordinary.headless = false;
  assert(!lease.Acquire(1));
  ordinary.headless = true;
  assert(!lease.Acquire(0) && !lease.Acquire(2));
  assert(ordinary.enables == 0 && !ordinary.record);
  assert(lease.Acquire(1));
  assert(!lease.Acquire(1) && !lease.Recover());
  assert(lease.state() == State::kStarting && ordinary.enables == 1);
  ordinary.ticks = 300;
  ordinary.device->device.started = true;
  lease.Update();
  assert(lease.state() == State::kDeviceStarted);
  lease.Release(2, true);
  assert(lease.state() == State::kDeviceStarted && ordinary.disables == 0);
  lease.Release(1, false);
  ordinary.ticks = 2299;
  lease.Release(1, false);  // Repeating release must not extend the grace period.
  lease.Update();
  assert(lease.state() == State::kWaitingToRelease && ordinary.disables == 0);
  ordinary.ticks = 2300;
  lease.Update();
  assert(lease.state() == State::kIdle && ordinary.disables == 1);
  assert(!ordinary.record && ordinary.device->device.disabled);

  DedicatedFixture cancelled;
  cancelled.cancel_during_save = true;
  AutomaticLease before_enable(cancelled);
  assert(before_enable.Recover() && !before_enable.Acquire(1));
  assert(cancelled.enables == 0 && !cancelled.record);
  cancelled.cancel_during_save = false;
  cancelled.owner_alive = true;
  assert(before_enable.Acquire(1));
  before_enable.Release(1, true);
  assert(before_enable.state() == State::kIdle && cancelled.disables == 1);

  DedicatedFixture hung;
  AutomaticLease timeout(hung);
  assert(timeout.Recover() && timeout.Acquire(1));
  hung.ticks = 3999;
  timeout.Update();
  assert(timeout.state() == State::kStarting);
  hung.ticks = 4000;
  timeout.Update();
  assert(timeout.state() == State::kIdle && hung.disables == 1);

  DedicatedFixture exited;
  AutomaticLease gone(exited);
  assert(gone.Recover() && gone.Acquire(1));
  exited.device->device.started = true;
  gone.Update();
  gone.Release(1, false);
  exited.owner_alive = false;
  gone.Update();
  assert(gone.state() == State::kIdle && exited.disables == 1);
}

void TestAutomaticRecovery() {
  using State = AutomaticLeaseState;
  DedicatedFixture running;
  {
    AutomaticLease previous(running);
    assert(previous.Recover() && previous.Acquire(1));
  }  // Simulate service exit without release. Ownership survives the instance.
  running.device->device.node = 18;
  AutomaticLease restarted(running);
  assert(restarted.Recover());
  assert(running.disables == 1 && !running.record && running.device->device.disabled);

  DedicatedFixture already_enabled;
  already_enabled.device->device = {17, false, true};
  AutomaticLease unowned(already_enabled);
  assert(unowned.Recover() && !unowned.Acquire(1));
  assert(already_enabled.enables == 0 && already_enabled.disables == 0);

  DedicatedFixture replaced;
  AutomaticLease active(replaced);
  assert(active.Recover() && active.Acquire(1));
  replaced.device = DedicatedDevice{{18, false, true}, L"unrelated"};
  active.Update();
  assert(active.state() == State::kRecoveryNeeded && replaced.disables == 0);
  AutomaticLease blocked(replaced);
  assert(!blocked.Recover() && !blocked.Acquire(1));
  assert(replaced.record == L"dedicated" && replaced.disables == 0);

  DedicatedFixture broken_storage;
  AutomaticLease unavailable(broken_storage);
  broken_storage.record_readable = false;
  assert(!unavailable.Recover() && !unavailable.Acquire(1));
  broken_storage.record_readable = true;
  assert(unavailable.Recover());
  broken_storage.record_writable = false;
  assert(!unavailable.Acquire(1) && broken_storage.enables == 0);

  DedicatedFixture partially_enabled;
  AutomaticLease rollback(partially_enabled);
  partially_enabled.enable_ok = false;
  assert(rollback.Recover() && !rollback.Acquire(1));
  assert(rollback.state() == State::kIdle && !partially_enabled.record);
  assert(partially_enabled.enables == 1 && partially_enabled.disables == 1);

  DedicatedFixture disable_rejected;
  AutomaticLease pending(disable_rejected);
  assert(pending.Recover() && pending.Acquire(1));
  disable_rejected.disable_ok = false;
  pending.Release(1, true);
  assert(pending.state() == State::kRecoveryNeeded && disable_rejected.record);
  assert(!pending.Acquire(1));
  disable_rejected.disable_ok = true;
  assert(pending.Recover());
  assert(!disable_rejected.record && disable_rejected.disables == 2);
}
}  // namespace

int main() {
  TestAutomaticLease();
  TestAutomaticRecovery();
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

  Fixture stopped_before_enable;
  stopped_before_enable.stop_at = 0;
  assert(RunLease(stopped_before_enable, 1) == LeaseResult::kUnavailable);
  assert(stopped_before_enable.enables == 0 && stopped_before_enable.disables == 0);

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
