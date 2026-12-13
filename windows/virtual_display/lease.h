#ifndef NEXUS_VIRTUAL_DISPLAY_LEASE_H_
#define NEXUS_VIRTUAL_DISPLAY_LEASE_H_

#include <cstdint>
#include <optional>

namespace virtual_display {

struct Device {
  uint32_t node;
  bool disabled;
  bool started;
};

inline bool IsDisabled(const Device& device) {
  return device.disabled && !device.started;
}

enum class LeaseResult {
  kRestored,
  kUnavailable,
  kEnableFailed,
  kStartFailed,
  kRestoreFailed,
};

// The backend resolves the same exact instance and hardware ID on every read.
// Only a node this lease successfully enabled may be disabled at teardown.
template <typename Backend>
LeaseResult RunLease(Backend& backend, uint32_t seconds,
                     std::optional<uint32_t> armed_node = std::nullopt) {
  const auto initial = backend.Read();
  if (!initial || (armed_node && initial->node != *armed_node) ||
      !IsDisabled(*initial) || !backend.SessionActive() || !backend.Wait(0)) {
    return LeaseResult::kUnavailable;
  }
  if (!backend.Enable(initial->node)) return LeaseResult::kEnableFailed;

  bool started = false;
  const auto begins = backend.Now();
  while (backend.SessionActive() && backend.Wait(0)) {
    const auto elapsed = backend.Now() - begins;
    const auto device = backend.Read();
    if (!device || device->node != initial->node ||
        (started && device->disabled)) {
      break;
    }
    if (!device->disabled && device->started && !started) {
      backend.Started();
      started = true;
    }
    if ((!started && elapsed >= 5000) || elapsed >= uint64_t{seconds} * 1000 ||
        !backend.Wait(100)) {
      break;
    }
  }

  const auto current = backend.Read();
  if (!current || current->node != initial->node ||
      (!current->disabled && !backend.Disable(current->node))) {
    return LeaseResult::kRestoreFailed;
  }
  return started ? LeaseResult::kRestored : LeaseResult::kStartFailed;
}

}  // namespace virtual_display

#endif  // NEXUS_VIRTUAL_DISPLAY_LEASE_H_
