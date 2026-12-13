#ifndef RUNNER_SCREEN_CONTROL_WIN32_H_
#define RUNNER_SCREEN_CONTROL_WIN32_H_

#include <windows.h>

#include <array>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <string>
#include <vector>

#include "screen_displays_win32.h"

namespace screen_control {

// All methods and low-level hook callbacks run on the runner's platform thread.
class Controller {
 public:
  using YieldCallback = std::function<void(int64_t session, bool active)>;
  using EndCallback = std::function<void(int64_t session)>;
  using TopologyCallback = std::function<void()>;
  enum class InputResult { kOk, kStale, kUnavailable };
  enum class ResolutionResult { kOk, kRefused, kStale, kUnavailable };

  explicit Controller(YieldCallback on_yield, EndCallback on_end = {},
                      TopologyCallback on_topology = {});
  ~Controller();
  Controller(const Controller&) = delete;
  Controller& operator=(const Controller&) = delete;

  bool Start(int64_t session, uint16_t display_id, const std::wstring& source,
             const std::wstring& target);
  InputResult Send(int64_t session, const std::vector<uint8_t>& packet);
  ResolutionResult SetResolution(int64_t session, DWORD width, DWORD height);
  void OnTopologyChange(UINT message, WPARAM wparam, LPARAM lparam);
  void Stop(int64_t session);
  void Close();

 private:
  struct Binding {
    std::wstring source;
    std::wstring target;
    std::vector<screen_displays::DisplayPath> paths;
    HMONITOR monitor;
    RECT bounds;
    RECT desktop;
    bool remote;
  };

  static thread_local Controller* hook_owner_;
  static LRESULT CALLBACK KeyboardHook(int code, WPARAM message, LPARAM data);
  static LRESULT CALLBACK MouseHook(int code, WPARAM message, LPARAM data);
  static void CALLBACK OnTimer(HWND window, UINT message, UINT_PTR id, DWORD time);

  static std::optional<Binding> BindDisplay(const std::wstring& source,
                                            const std::wstring& target);
  bool BindingIsCurrent() const;
  void CloseGrant(bool notify_end);
  void RestoreResolution();
  bool UpdateYield();
  void NoteLocalInput();
  bool ReleaseHeld();
  bool ReleaseKey(size_t vk);
  bool ReleaseUnusedModifiers();
  bool ReleaseButton(size_t button);
  bool SendKeys(const uint32_t* usages, size_t count, bool tap);
  bool ApplyKey(uint32_t hid, bool down, uint8_t modifiers);
  bool ApplyShortcut(uint8_t id);
  bool ApplyPointer(uint8_t kind, uint8_t button, bool down, float x, float y);

  YieldCallback on_yield_;
  EndCallback on_end_;
  TopologyCallback on_topology_;
  struct ResolutionState;
  std::unique_ptr<ResolutionState> resolution_;
  bool transitioning_ = false;
  bool close_pending_ = false;
  bool end_pending_ = false;
  bool topology_pending_ = false;
  ResolutionResult ApplyResolution(DWORD width, DWORD height);
  std::optional<int64_t> newest_session_;
  std::optional<int64_t> active_session_;
  uint16_t display_id_ = 0;
  std::optional<Binding> binding_;
  HHOOK keyboard_hook_ = nullptr;
  HHOOK mouse_hook_ = nullptr;
  UINT_PTR timer_ = 0;
  ULONGLONG yield_until_ = 0;
  bool yield_reported_ = false;
  POINT physical_anchor_{};
  std::optional<ULONGLONG> physical_anchor_time_;
  // Indexed by virtual key so HID aliases cannot claim the same Win32 key.
  std::array<uint32_t, 256> held_keys_{};
  std::array<uint8_t, 256> key_modifiers_{};
  uint8_t synthesized_modifiers_ = 0;
  std::array<bool, 3> held_buttons_{};
};

}  // namespace screen_control

#endif  // RUNNER_SCREEN_CONTROL_WIN32_H_
