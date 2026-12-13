#include "screen_display_channel.h"

#include <utility>

#include "rdp_displays_win32.h"
#include "screen_modes_win32.h"
#include "screen_session_win32.h"
#include "utils.h"

namespace {
using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;

const EncodableValue* Find(const EncodableMap* args, const char* name) {
  if (!args) return nullptr;
  const auto it = args->find(EncodableValue(name));
  return it == args->end() ? nullptr : &it->second;
}

std::optional<int64_t> ReadInt(const EncodableValue* value) {
  if (const auto* narrow = std::get_if<int32_t>(value)) return *narrow;
  if (const auto* wide = std::get_if<int64_t>(value)) return *wide;
  return std::nullopt;
}

bool IsDisplayIdentity(const std::string* value) {
  return value && !value->empty() && value->size() <= 1024 &&
         value->find('\0') == std::string::npos;
}

bool IsActiveConsoleSession() {
  DWORD session = 0;
  return ::ProcessIdToSessionId(::GetCurrentProcessId(), &session) &&
         session != 0 && session == ::WTSGetActiveConsoleSessionId();
}

EncodableValue DisplaySnapshot(const char* state, EncodableList paths = {}) {
  return EncodableValue(EncodableMap{
      {EncodableValue("state"), EncodableValue(state)},
      {EncodableValue("paths"), EncodableValue(std::move(paths))},
  });
}
}  // namespace

ScreenDisplayChannel::ScreenDisplayChannel(flutter::BinaryMessenger* messenger,
                                           HWND window)
    : channel_(messenger, "nexus/screen-displays",
               &flutter::StandardMethodCodec::GetInstance()),
      window_(window),
      monitor_notifications_(screen_displays::RegisterMonitorNotifications(window)),
      session_notifications_(::WTSRegisterSessionNotification(window, NOTIFY_FOR_THIS_SESSION) != FALSE),
      control_([this](int64_t session, bool active) {
        channel_.InvokeMethod("controlYield", std::make_unique<EncodableValue>(
            EncodableMap{{EncodableValue("session"), EncodableValue(session)},
                         {EncodableValue("active"), EncodableValue(active)}}));
      }, [this](int64_t session) {
        channel_.InvokeMethod("controlEnded", std::make_unique<EncodableValue>(session));
      }, [this]() {
        channel_.InvokeMethod("topologyChanged", nullptr);
      }) {
  channel_.SetMethodCallHandler(
      [this](const flutter::MethodCall<EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
        const auto* args = std::get_if<EncodableMap>(call.arguments());
        if (call.method_name() == "startControl") {
          const auto session = ReadInt(Find(args, "session"));
          const auto display = ReadInt(Find(args, "displayId"));
          const auto* source = std::get_if<std::string>(Find(args, "source"));
          const auto* target = std::get_if<std::string>(Find(args, "target"));
          const bool started = monitor_notifications_ && session_notifications_ &&
              screen_displays::IsSharingDesktopActive() && session && display &&
              *display >= 1 && *display <= UINT16_MAX &&
              IsDisplayIdentity(source) && IsDisplayIdentity(target) &&
              control_.Start(*session, static_cast<uint16_t>(*display),
                             Utf16FromUtf8(*source), Utf16FromUtf8(*target));
          result->Success(EncodableValue(started));
          return;
        }
        if (call.method_name() == "sendControlInput") {
          const auto session = ReadInt(Find(args, "session"));
          const auto* packet = std::get_if<std::vector<uint8_t>>(Find(args, "packet"));
          // Even an absent/non-Uint8List packet must not mask a stale session.
          static const std::vector<uint8_t> kEmptyPacket;
          const auto status = session ? control_.Send(*session, packet ? *packet : kEmptyPacket)
              : screen_control::Controller::InputResult::kStale;
          switch (status) {
            case screen_control::Controller::InputResult::kOk:
              result->Success();
              break;
            case screen_control::Controller::InputResult::kStale:
              result->Error("stale", "Screen control session is no longer active");
              break;
            case screen_control::Controller::InputResult::kUnavailable:
              result->Error("unavailable", "Windows screen control ended");
              break;
          }
          return;
        }
        if (call.method_name() == "setControlResolution") {
          const auto session = ReadInt(Find(args, "session"));
          const auto width = ReadInt(Find(args, "width"));
          const auto height = ReadInt(Find(args, "height"));
          if (!session || !width || !height || *width < 1 || *height < 1 ||
              *width > UINT16_MAX || *height > UINT16_MAX) {
            result->Error("invalid", "Expected a session and positive display dimensions");
            return;
          }
          using Status = screen_control::Controller::ResolutionResult;
          switch (control_.SetResolution(*session, static_cast<DWORD>(*width),
                                        static_cast<DWORD>(*height))) {
            case Status::kOk:
              result->Success(EncodableValue(true));
              break;
            case Status::kRefused:
              result->Success(EncodableValue(false));
              break;
            case Status::kStale:
              result->Error("stale", "Screen control session is no longer active");
              break;
            case Status::kUnavailable:
              result->Error("unavailable", "Windows screen control ended");
              break;
          }
          return;
        }
        if (call.method_name() == "stopControl") {
          const auto session = ReadInt(Find(args, "session"));
          if (session) control_.Stop(*session);
          result->Success();
          return;
        }
        if (call.method_name() == "listModes") {
          if (!args) {
            result->Error("invalid", "Expected a display binding");
            return;
          }
          const auto source_entry = args->find(EncodableValue("source"));
          const auto target_entry = args->find(EncodableValue("target"));
          const auto* source = source_entry == args->end()
                                   ? nullptr
                                   : std::get_if<std::string>(&source_entry->second);
          const auto* target = target_entry == args->end()
                                   ? nullptr
                                   : std::get_if<std::string>(&target_entry->second);
          if (!source || !target) {
            result->Error("invalid", "Expected a display binding");
            return;
          }
          EncodableList output;
          if (monitor_notifications_ && session_notifications_ &&
              screen_displays::IsSharingDesktopActive()) {
            for (const auto& mode : screen_displays::ReadDisplayModes(
                     Utf16FromUtf8(*source), Utf16FromUtf8(*target))) {
              output.emplace_back(EncodableMap{
                  {EncodableValue("width"), EncodableValue(int64_t{mode.width})},
                  {EncodableValue("height"), EncodableValue(int64_t{mode.height})},
                  {EncodableValue("refreshHz"), EncodableValue(int64_t{mode.refresh_hz})},
                  {EncodableValue("current"), EncodableValue(mode.current)},
              });
            }
          }
          result->Success(EncodableValue(std::move(output)));
          return;
        }
        if (call.method_name() != "activePaths") {
          result->NotImplemented();
          return;
        }
        if (!monitor_notifications_ || !session_notifications_) {
          result->Error("unavailable", "Display notifications are unavailable");
          return;
        }
        if (!screen_displays::IsSharingDesktopActive()) {
          result->Success(DisplaySnapshot("inactive"));
          return;
        }
        if (::GetSystemMetrics(SM_REMOTESESSION)) {
          EncodableList output;
          for (const auto& path : screen_displays::ReadRdpDisplays()) {
            output.emplace_back(EncodableMap{
                {EncodableValue("source"), EncodableValue(Utf8FromUtf16(path.source.c_str()))},
                {EncodableValue("target"), EncodableValue(Utf8FromUtf16(path.target.c_str()))},
                {EncodableValue("name"), EncodableValue("RDP")},
            });
          }
          result->Success(DisplaySnapshot("rdp", std::move(output)));
          return;
        }
        const bool was_console = IsActiveConsoleSession();
        const auto paths = screen_displays::ReadActivePaths();
        if (!paths) {
          result->Error("unavailable", "Cannot enumerate active displays");
          return;
        }
        EncodableList output;
        for (const auto& path : *paths) {
          output.emplace_back(EncodableMap{
              {EncodableValue("source"),
               EncodableValue(Utf8FromUtf16(path.source.c_str()))},
              {EncodableValue("target"),
               EncodableValue(Utf8FromUtf16(path.target.c_str()))},
              {EncodableValue("name"),
               EncodableValue(Utf8FromUtf16(path.name.c_str()))},
          });
        }
        if (!screen_displays::IsSharingDesktopActive()) {
          result->Success(DisplaySnapshot("inactive"));
          return;
        }
        const bool is_console = was_console && IsActiveConsoleSession() &&
                                !::GetSystemMetrics(SM_REMOTESESSION);
        result->Success(DisplaySnapshot(is_console ? "console" : "other",
                                        std::move(output)));
      });
}

ScreenDisplayChannel::~ScreenDisplayChannel() {
  channel_.SetMethodCallHandler(nullptr);
  if (session_notifications_) ::WTSUnRegisterSessionNotification(window_);
  if (monitor_notifications_) {
    ::UnregisterDeviceNotification(monitor_notifications_);
  }
}

void ScreenDisplayChannel::OnWindowMessage(UINT message, WPARAM wparam,
                                            LPARAM lparam) {
  control_.OnTopologyChange(message, wparam, lparam);
}
