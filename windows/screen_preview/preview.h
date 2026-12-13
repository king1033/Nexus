#ifndef NEXUS_SCREEN_PREVIEW_PREVIEW_H_
#define NEXUS_SCREEN_PREVIEW_PREVIEW_H_

#include <d3d11.h>
#include <dxgi1_2.h>
#include <mfapi.h>
#include <mftransform.h>
#include <wrl/client.h>

#include <cstdint>
#include <optional>
#include <string>
#include <vector>

namespace screen_preview {

struct FrameSize {
  int width = 640;
  int height = 360;
  size_t pixels() const { return static_cast<size_t>(width) * height; }
  size_t nv12_bytes() const { return pixels() * 3 / 2; }
};

FrameSize FitFrame(int width, int height, FrameSize limit);
inline constexpr size_t kMaxPayload = 4 * 1024 * 1024;

class Capture {
 public:
  Capture() = default;
  ~Capture();
  Capture(const Capture&) = delete;
  Capture& operator=(const Capture&) = delete;

  HRESULT Open(const wchar_t* source, const wchar_t* target,
               std::optional<FrameSize> limit = std::nullopt);
  FrameSize size() const { return size_; }
  bool IsBound() const;
  // An empty result indicates that neither the desktop nor the pointer changed.
  HRESULT Read(std::vector<uint8_t>& nv12);

 private:
  bool UpdatePointer(const DXGI_OUTDUPL_FRAME_INFO& info);
  HRESULT OpenRdp(std::optional<FrameSize> limit);
  HRESULT ReadRdp(std::vector<uint8_t>& nv12);

  HDC rdp_memory_ = nullptr;
  HBITMAP rdp_bitmap_ = nullptr;
  HGDIOBJ rdp_original_ = nullptr;
  void* rdp_bits_ = nullptr;
  RECT rdp_bounds_{};
  FrameSize size_;
  FrameSize rdp_size_;
  bool rdp_ = false;
  std::wstring source_;
  std::wstring target_;
  DXGI_OUTPUT_DESC description_{};
  Microsoft::WRL::ComPtr<IDXGIFactory1> factory_;
  Microsoft::WRL::ComPtr<IDXGIOutput1> output_;
  Microsoft::WRL::ComPtr<ID3D11DeviceContext> context_;
  Microsoft::WRL::ComPtr<IDXGIOutputDuplication> duplication_;
  Microsoft::WRL::ComPtr<ID3D11Texture2D> staging_;
  D3D11_TEXTURE2D_DESC staging_desc_{};
  DXGI_OUTDUPL_POINTER_POSITION pointer_position_{};
  DXGI_OUTDUPL_POINTER_SHAPE_INFO pointer_shape_{};
  std::vector<uint8_t> pointer_bytes_;
  bool first_frame_ = true;
};

struct EncodedFrame {
  std::vector<uint8_t> payload;
  uint32_t timestamp_ms = 0;
  uint8_t flags = 0;
};

class Encoder {
 public:
  HRESULT Open(FrameSize size, int fps, int bitrate_kbps);
  HRESULT Submit(const std::vector<uint8_t>& nv12, int64_t timestamp_ms);
  // An empty payload indicates that the encoder needs another input frame.
  HRESULT Read(EncodedFrame& frame);

 private:
  Microsoft::WRL::ComPtr<IMFTransform> encoder_;
  FrameSize size_;
  int fps_ = 15;
  MFT_OUTPUT_STREAM_INFO output_info_{};
  std::vector<uint8_t> sps_;
  std::vector<uint8_t> pps_;
  bool started_ = false;
};

}  // namespace screen_preview

#endif  // NEXUS_SCREEN_PREVIEW_PREVIEW_H_
