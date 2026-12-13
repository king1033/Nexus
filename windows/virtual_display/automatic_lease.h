#ifndef NEXUS_VIRTUAL_DISPLAY_AUTOMATIC_LEASE_H_
#define NEXUS_VIRTUAL_DISPLAY_AUTOMATIC_LEASE_H_

#include <string>
#include <utility>

#include "lease.h"

namespace virtual_display {

struct DedicatedDevice {
  Device device;
  // Stable, verified identity of the provisioned device across service runs.
  // A DEVINST is only valid in the current device tree.
  std::wstring identity;
};

enum class AutomaticLeaseState {
  kRecoveryNeeded,
  kIdle,
  kStarting,
  kDeviceStarted,
  kWaitingToRelease,
};

// Called serially by the service. The backend owns an exclusively provisioned
// device, revalidates its identity before each mutation, and stores ownership
// durably in an administrator-protected location. Enable and Disable must
// finish their device change before returning. Owner identifiers refer to
// authenticated connections with a live process handle and validated session.
// Only the desktop can establish that a started node has a capturable output.
template <typename Backend>
class AutomaticLease {
 public:
  explicit AutomaticLease(Backend& backend) : backend_(backend) {}
  AutomaticLease(const AutomaticLease&) = delete;
  AutomaticLease& operator=(const AutomaticLease&) = delete;

  AutomaticLeaseState state() const { return state_; }

  // The backend distinguishes a missing record from an unreadable one.
  bool Recover() {
    if (state_ != AutomaticLeaseState::kRecoveryNeeded) {
      return state_ == AutomaticLeaseState::kIdle;
    }
    std::optional<std::wstring> record;
    if (!backend_.ReadOwnership(record)) return false;
    if (record) return Restore(*record);
    state_ = AutomaticLeaseState::kIdle;
    return true;
  }

  bool Acquire(uint64_t owner) {
    if (state_ != AutomaticLeaseState::kIdle || owner == 0 ||
        !backend_.OwnerActive(owner) || !backend_.CanAcquire(owner)) {
      return false;
    }
    const auto candidate = backend_.ReadDedicated();
    if (!candidate || candidate->identity.empty() ||
        !IsDisabled(candidate->device)) {
      return false;
    }

    // Write intent before enable so a service crash in the call can be
    // recovered. This is valid only for the exclusively provisioned device.
    state_ = AutomaticLeaseState::kRecoveryNeeded;
    if (!backend_.SaveOwnership(candidate->identity)) return false;
    const auto current = backend_.ReadDedicated();
    if (!current || current->identity != candidate->identity ||
        current->device.node != candidate->device.node ||
        !IsDisabled(current->device) || !backend_.OwnerActive(owner) ||
        !backend_.CanAcquire(owner)) {
      ForgetOwnership();  // The device mutation was never attempted.
      return false;
    }
    const bool enabled = backend_.Enable(*current);
    if (!enabled || !backend_.OwnerActive(owner)) {
      Restore(current->identity, current->device.node);
      return false;
    }

    owned_ = current;
    owner_ = owner;
    state_ = AutomaticLeaseState::kStarting;
    deadline_ = backend_.Now() + kStartupMs;
    return true;
  }

  void Update() {
    if (!owned_) return;
    const auto current = backend_.ReadDedicated();
    if (!backend_.OwnerActive(owner_) || !current ||
        current->identity != owned_->identity ||
        current->device.node != owned_->device.node ||
        (state_ != AutomaticLeaseState::kStarting &&
         (current->device.disabled || !current->device.started))) {
      EndLease();
      return;
    }

    if (state_ == AutomaticLeaseState::kStarting) {
      if (backend_.Now() >= deadline_) {
        EndLease();
      } else if (current->device.started) {
        state_ = AutomaticLeaseState::kDeviceStarted;
      }
    } else if (state_ == AutomaticLeaseState::kWaitingToRelease &&
               backend_.Now() >= deadline_) {
      EndLease();
    }
  }

  void Release(uint64_t owner, bool immediate) {
    if (!owned_ || owner != owner_) return;
    if (immediate || state_ == AutomaticLeaseState::kStarting ||
        !backend_.OwnerActive(owner_)) {
      EndLease();
      return;
    }
    if (state_ == AutomaticLeaseState::kDeviceStarted) {
      deadline_ = backend_.Now() + kIdleMs;
      state_ = AutomaticLeaseState::kWaitingToRelease;
    }
  }

 private:
  static constexpr uint64_t kStartupMs = 4000;
  static constexpr uint64_t kIdleMs = 2000;

  void EndLease() {
    const auto owned = std::move(*owned_);
    owned_.reset();
    owner_ = 0;
    state_ = AutomaticLeaseState::kRecoveryNeeded;
    Restore(owned.identity, owned.device.node);
  }

  bool Restore(const std::wstring& identity,
               std::optional<uint32_t> node = std::nullopt) {
    if (identity.empty()) return false;
    auto current = backend_.ReadDedicated();
    if (!current || current->identity != identity ||
        (node && current->device.node != *node)) {
      return false;
    }
    if (!IsDisabled(current->device)) {
      const auto disabling = current->device.node;
      if (current->device.disabled || !backend_.Disable(*current)) return false;
      current = backend_.ReadDedicated();
      if (!current || current->identity != identity ||
          current->device.node != disabling || !IsDisabled(current->device)) {
        return false;
      }
    }
    return ForgetOwnership();
  }

  bool ForgetOwnership() {
    if (!backend_.ClearOwnership()) return false;
    state_ = AutomaticLeaseState::kIdle;
    return true;
  }

  Backend& backend_;
  AutomaticLeaseState state_ = AutomaticLeaseState::kRecoveryNeeded;
  std::optional<DedicatedDevice> owned_;
  uint64_t owner_ = 0;
  uint64_t deadline_ = 0;
};

}  // namespace virtual_display

#endif  // NEXUS_VIRTUAL_DISPLAY_AUTOMATIC_LEASE_H_
