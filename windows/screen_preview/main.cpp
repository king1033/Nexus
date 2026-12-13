#include "preview.h"

#include <chrono>
#include <cstdio>
#include <thread>

namespace {

using namespace screen_preview;
using Clock = std::chrono::steady_clock;
// The two-argument diagnostic invocation keeps the original helper protocol.
int ReadInt(const wchar_t* text, int min, int max) {
  int value = 0;
  for (; *text; ++text) {
    if (*text < L'0' || *text > L'9') return 0;
    value = value * 10 + (*text - L'0');
    if (value > max) return 0;
  }
  return value >= min ? value : 0;
}

int Fail(const char* operation, HRESULT hr) {
  std::fprintf(stderr, "nexus-screen-preview: %s (0x%08lX)\n", operation,
               static_cast<unsigned long>(hr));
  return 1;
}

bool WriteBytes(HANDLE output, const void* bytes, DWORD size) {
  DWORD written = 0;
  return WriteFile(output, bytes, size, &written, nullptr) && written == size;
}

void AppendU32(std::vector<uint8_t>& record, uint32_t value) {
  for (int i = 0; i < 4; ++i) {
    record.push_back(static_cast<uint8_t>(value));
    value >>= 8;
  }
}

int Run(HANDLE input, HANDLE output, const wchar_t* source,
        const wchar_t* target, std::optional<FrameSize> limit, int fps,
        int bitrate_kbps) {
  Capture capture;
  HRESULT hr = capture.Open(source, target, limit);
  if (FAILED(hr)) return Fail("open selected display", hr);
  Encoder encoder;
  hr = encoder.Open(capture.size(), fps, bitrate_kbps);
  if (FAILED(hr)) return Fail("open H.264 encoder", hr);

  if (!capture.IsBound()) {
    return Fail("display binding changed", DXGI_ERROR_ACCESS_LOST);
  }
  if (!WriteBytes(output, limit ? "NSP2" : "NSP1", 4)) {
    return Fail("write ready marker", E_FAIL);
  }
  if (limit) {
    std::vector<uint8_t> size;
    AppendU32(size, capture.size().width);
    AppendU32(size, capture.size().height);
    if (!WriteBytes(output, size.data(), static_cast<DWORD>(size.size()))) {
      return Fail("write frame dimensions", E_FAIL);
    }
  }
  const auto frame_interval = std::chrono::milliseconds((1000 + fps - 1) / fps);
  const auto start = Clock::now();
  auto next_frame = start;
  EncodedFrame frame;
  std::vector<uint8_t> nv12;
  std::vector<uint8_t> record;
  for (;;) {
    uint8_t command{};
    DWORD count = 0;
    if (!ReadFile(input, &command, 1, &count, nullptr)) {
      const DWORD error = GetLastError();
      if (error == ERROR_BROKEN_PIPE || error == ERROR_HANDLE_EOF ||
          error == ERROR_NO_DATA) {
        return 0;
      }
      return Fail("read command", HRESULT_FROM_WIN32(error));
    }
    if (count == 0) return 0;
    if (command != 0x01) return Fail("invalid command", E_INVALIDARG);

    std::this_thread::sleep_until(next_frame);

    // A queued encoder sample belongs to an earlier acquisition. Preserve
    // its timestamp and produce at most one output for this command.
    hr = encoder.Read(frame);
    if (FAILED(hr)) return Fail("read encoded frame", hr);
    if (frame.payload.empty()) {
      if (!capture.IsBound()) {
        return Fail("display binding changed", DXGI_ERROR_ACCESS_LOST);
      }
      const auto timestamp =
          std::chrono::duration_cast<std::chrono::milliseconds>(Clock::now() - start);
      hr = capture.Read(nv12);
      if (FAILED(hr)) return Fail("capture selected display", hr);
      if (!nv12.empty()) {
        hr = encoder.Submit(nv12, timestamp.count());
        if (FAILED(hr)) return Fail("encode captured frame", hr);
        hr = encoder.Read(frame);
        if (FAILED(hr)) return Fail("read encoded frame", hr);
      }
    }

    record.clear();
    AppendU32(record, static_cast<uint32_t>(frame.payload.size()));
    if (!frame.payload.empty()) {
      AppendU32(record, frame.timestamp_ms);
      record.push_back(frame.flags);
      record.insert(record.end(), frame.payload.begin(), frame.payload.end());
    }
    if (!capture.IsBound()) {
      return Fail("display binding changed", DXGI_ERROR_ACCESS_LOST);
    }
    if (!WriteBytes(output, record.data(), static_cast<DWORD>(record.size()))) {
      return Fail("write frame record", E_FAIL);
    }
    next_frame = Clock::now() + frame_interval;
  }
}

}  // namespace

int wmain(int argc, wchar_t* argv[]) {
  if ((argc != 3 && argc != 7) || !*argv[1] || !*argv[2]) {
    return Fail("expected a GDI source and a monitor interface path", E_INVALIDARG);
  }
  std::optional<FrameSize> limit;
  int fps = 15;
  int bitrate_kbps = 1000;
  if (argc == 7) {
    const int width = ReadInt(argv[3], 320, 3840);
    const int height = ReadInt(argv[4], 240, 2160);
    fps = ReadInt(argv[5], 1, 60);
    bitrate_kbps = ReadInt(argv[6], 150, 12000);
    if (!width || !height || !fps || !bitrate_kbps) {
      return Fail("invalid capture profile", E_INVALIDARG);
    }
    limit = FrameSize{width, height};
  }
  const HANDLE input = GetStdHandle(STD_INPUT_HANDLE);
  const HANDLE output = GetStdHandle(STD_OUTPUT_HANDLE);
  if (GetFileType(input) != FILE_TYPE_PIPE || GetFileType(output) != FILE_TYPE_PIPE) {
    return Fail("expected redirected pipes", E_INVALIDARG);
  }
  if (!SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2)) {
    return Fail("set per-monitor DPI awareness", HRESULT_FROM_WIN32(GetLastError()));
  }
  HRESULT hr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  if (FAILED(hr)) return Fail("initialize COM", hr);
  hr = MFStartup(MF_VERSION, MFSTARTUP_NOSOCKET);
  const int result = SUCCEEDED(hr) ? Run(input, output, argv[1], argv[2], limit, fps, bitrate_kbps)
                                   : Fail("initialize Media Foundation", hr);
  if (SUCCEEDED(hr)) MFShutdown();
  CoUninitialize();
  return result;
}
