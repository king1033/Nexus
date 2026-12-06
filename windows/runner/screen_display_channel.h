#ifndef RUNNER_SCREEN_DISPLAY_CHANNEL_H_
#define RUNNER_SCREEN_DISPLAY_CHANNEL_H_

#include <windows.h>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include "screen_control_win32.h"

class ScreenDisplayChannel {
 public:
  ScreenDisplayChannel(flutter::BinaryMessenger* messenger, HWND window);
  ~ScreenDisplayChannel();

  ScreenDisplayChannel(const ScreenDisplayChannel&) = delete;
  ScreenDisplayChannel& operator=(const ScreenDisplayChannel&) = delete;

  void OnWindowMessage(UINT message, WPARAM wparam, LPARAM lparam);

 private:
  flutter::MethodChannel<flutter::EncodableValue> channel_;
  HWND window_;
  HDEVNOTIFY monitor_notifications_;
  bool session_notifications_;
  screen_control::Controller control_;
};

#endif  // RUNNER_SCREEN_DISPLAY_CHANNEL_H_
