#include "preview.h"

#include "../runner/rdp_displays_win32.h"
#include "../runner/screen_displays_win32.h"
#include "../runner/screen_session_win32.h"

#include <algorithm>
#include <array>
#include <climits>

namespace screen_preview {
namespace {

using Microsoft::WRL::ComPtr;

bool SameName(const wchar_t* left, const wchar_t* right) {
  return CompareStringOrdinal(left, -1, right, -1, TRUE) == CSTR_EQUAL;
}

bool HasUniquePath(const std::vector<screen_displays::DisplayPath>& paths,
                   const wchar_t* source, const wchar_t* target) {
  size_t sources = 0, targets = 0;
  bool paired = false;
  for (const auto& path : paths) {
    const bool source_matches = SameName(source, path.source.c_str());
    const bool target_matches = SameName(target, path.target.c_str());
    if (source_matches) ++sources;
    if (target_matches) ++targets;
    paired |= source_matches && target_matches;
  }
  return paired && sources == 1 && targets == 1;
}

bool HasActiveBinding(const wchar_t* source, const wchar_t* target) {
  if (!screen_displays::IsSharingDesktopActive()) return false;
  const auto paths = screen_displays::ReadActivePaths();
  return paths && HasUniquePath(*paths, source, target);
}

using Bgr = std::array<uint8_t, 3>;

int PointerHeight(const DXGI_OUTDUPL_POINTER_SHAPE_INFO& shape) {
  const bool monochrome =
      shape.Type == DXGI_OUTDUPL_POINTER_SHAPE_TYPE_MONOCHROME;
  return static_cast<int>(monochrome ? shape.Height / 2 : shape.Height);
}

bool ValidPointerShape(const DXGI_OUTDUPL_POINTER_SHAPE_INFO& shape,
                       size_t size) {
  constexpr UINT kMaxDimension = D3D11_REQ_TEXTURE2D_U_OR_V_DIMENSION;
  if (!shape.Width || !shape.Height || shape.Width > kMaxDimension ||
      shape.Height > 2 * kMaxDimension || !shape.Pitch ||
      shape.Height > size / shape.Pitch) {
    return false;
  }
  switch (shape.Type) {
    case DXGI_OUTDUPL_POINTER_SHAPE_TYPE_MONOCHROME:
      return shape.Height % 2 == 0 && shape.Pitch >= (shape.Width + 7) / 8;
    case DXGI_OUTDUPL_POINTER_SHAPE_TYPE_COLOR:
    case DXGI_OUTDUPL_POINTER_SHAPE_TYPE_MASKED_COLOR:
      return shape.Pitch >= shape.Width * 4;
    default:
      return false;
  }
}

void BlendPointer(Bgr& pixel, const DXGI_OUTDUPL_POINTER_SHAPE_INFO& shape,
                  const uint8_t* bytes, int x, int y) {
  const size_t row = static_cast<size_t>(y) * shape.Pitch;
  if (shape.Type == DXGI_OUTDUPL_POINTER_SHAPE_TYPE_MONOCHROME) {
    const uint8_t mask = static_cast<uint8_t>(0x80u >> (x % 8));
    const size_t offset = row + x / 8;
    const bool and_bit = (bytes[offset] & mask) != 0;
    const size_t xor_offset = static_cast<size_t>(PointerHeight(shape)) * shape.Pitch;
    const bool xor_bit = (bytes[offset + xor_offset] & mask) != 0;
    for (auto& channel : pixel) {
      channel = static_cast<uint8_t>((and_bit ? channel : 0) ^ (xor_bit ? 255 : 0));
    }
    return;
  }
  const uint8_t* color = bytes + row + static_cast<size_t>(x) * 4;
  const int alpha = color[3];
  for (size_t i = 0; i < pixel.size(); ++i) {
    if (shape.Type == DXGI_OUTDUPL_POINTER_SHAPE_TYPE_MASKED_COLOR) {
      pixel[i] = alpha == 255 ? pixel[i] ^ color[i] : color[i];
    } else {
      pixel[i] = static_cast<uint8_t>(
          (color[i] * alpha + pixel[i] * (255 - alpha) + 127) / 255);
    }
  }
}

// The duplication texture stays unrotated. Sample the desktop and the pointer
// in the same logical coordinates, before scaling and chroma subsampling.
void ConvertToNv12(const D3D11_MAPPED_SUBRESOURCE& mapped, int width, int height,
                   DXGI_MODE_ROTATION rotation, std::vector<uint8_t>& nv12,
                   FrameSize size,
                   const DXGI_OUTDUPL_POINTER_POSITION* pointer = nullptr,
                   const DXGI_OUTDUPL_POINTER_SHAPE_INFO* shape = nullptr,
                   const uint8_t* pointer_bytes = nullptr) {
  const auto fit = FrameSize{
      std::max(2, std::min(size.width, size.height * width / height) & ~1),
      std::max(2, std::min(size.height, size.width * height / width) & ~1)};
  const int left = ((size.width - fit.width) / 2) & ~1;
  const int top = ((size.height - fit.height) / 2) & ~1;
  nv12.assign(size.nv12_bytes(), 128);
  std::fill_n(nv12.data(), size.pixels(), uint8_t{16});

  const auto* bgra = static_cast<const uint8_t*>(mapped.pData);
  auto pixel = [&](int out_x, int out_y) {
    const int x = out_x * width / fit.width;
    const int y = out_y * height / fit.height;
    int texture_x = x, texture_y = y;
    switch (rotation) {
      case DXGI_MODE_ROTATION_ROTATE90:
        texture_x = y;
        texture_y = width - 1 - x;
        break;
      case DXGI_MODE_ROTATION_ROTATE180:
        texture_x = width - 1 - x;
        texture_y = height - 1 - y;
        break;
      case DXGI_MODE_ROTATION_ROTATE270:
        texture_x = height - 1 - y;
        texture_y = x;
        break;
      default:
        break;
    }
    const auto* p = bgra + static_cast<size_t>(texture_y) * mapped.RowPitch + texture_x * 4;
    Bgr color{p[0], p[1], p[2]};
    if (pointer) {
      const int64_t px = static_cast<int64_t>(x) - pointer->Position.x;
      const int64_t py = static_cast<int64_t>(y) - pointer->Position.y;
      if (px >= 0 && px < shape->Width && py >= 0 && py < PointerHeight(*shape)) {
        BlendPointer(color, *shape, pointer_bytes, static_cast<int>(px),
                     static_cast<int>(py));
      }
    }
    return color;
  };

  for (int y = 0; y < fit.height; y += 2) {
    auto* luma = nv12.data() + (top + y) * size.width + left;
    auto* chroma = nv12.data() + size.pixels() + (top + y) / 2 * size.width + left;
    for (int x = 0; x < fit.width; x += 2) {
      int sum_b = 0, sum_g = 0, sum_r = 0;
      for (int dy = 0; dy < 2; ++dy) {
        for (int dx = 0; dx < 2; ++dx) {
          const auto p = pixel(x + dx, y + dy);
          const int b = p[0], g = p[1], r = p[2];
          sum_b += b;
          sum_g += g;
          sum_r += r;
          luma[dy * size.width + x + dx] =
              static_cast<uint8_t>(((66 * r + 129 * g + 25 * b + 128) >> 8) + 16);
        }
      }
      // BT.601 studio range, averaging each 2x2 chroma block.
      const int b = (sum_b + 2) / 4, g = (sum_g + 2) / 4, r = (sum_r + 2) / 4;
      chroma[x] = static_cast<uint8_t>((-38 * r - 74 * g + 112 * b + 32896) >> 8);
      chroma[x + 1] = static_cast<uint8_t>((112 * r - 94 * g - 18 * b + 32896) >> 8);
    }
  }
}

}  // namespace

FrameSize FitFrame(int width, int height, FrameSize limit) {
  // Preserve the source aspect ratio without upscaling. NV12 needs even edges.
  const auto fit_width = std::min<int64_t>({width, limit.width,
                                           int64_t{limit.height} * width / height});
  const auto fit_height = std::min<int64_t>({height, limit.height,
                                            int64_t{limit.width} * height / width});
  return {std::max(2, static_cast<int>(fit_width) & ~1),
          std::max(2, static_cast<int>(fit_height) & ~1)};
}

Capture::~Capture() {
  if (rdp_original_ && rdp_original_ != HGDI_ERROR) {
    ::SelectObject(rdp_memory_, rdp_original_);
  }
  if (rdp_memory_) ::DeleteDC(rdp_memory_);
  if (rdp_bitmap_) ::DeleteObject(rdp_bitmap_);
}

HRESULT Capture::OpenRdp(std::optional<FrameSize> limit) {
  const auto bounds = screen_displays::ReadRdpBounds(source_, target_);
  if (!bounds) return DXGI_ERROR_NOT_FOUND;
  rdp_bounds_ = *bounds;
  const int64_t width = int64_t{bounds->right} - bounds->left;
  const int64_t height = int64_t{bounds->bottom} - bounds->top;
  if (width > INT_MAX || height > INT_MAX) return DXGI_ERROR_UNSUPPORTED;
  // Scale in GDI before allocating a CPU buffer, even on very large desktops.
  rdp_size_ = FitFrame(static_cast<int>(width), static_cast<int>(height),
                       limit.value_or(FrameSize{}));
  if (limit) size_ = rdp_size_;
  rdp_memory_ = ::CreateCompatibleDC(nullptr);
  if (!rdp_memory_) return E_FAIL;
  BITMAPINFO info{};
  info.bmiHeader.biSize = sizeof(info.bmiHeader);
  info.bmiHeader.biWidth = rdp_size_.width;
  info.bmiHeader.biHeight = -rdp_size_.height;
  info.bmiHeader.biPlanes = 1;
  info.bmiHeader.biBitCount = 32;
  info.bmiHeader.biCompression = BI_RGB;
  rdp_bitmap_ = ::CreateDIBSection(rdp_memory_, &info, DIB_RGB_COLORS,
                                   &rdp_bits_, nullptr, 0);
  if (!rdp_bitmap_ || !rdp_bits_) return E_FAIL;
  rdp_original_ = ::SelectObject(rdp_memory_, rdp_bitmap_);
  return rdp_original_ && rdp_original_ != HGDI_ERROR ? S_OK : E_FAIL;
}

HRESULT Capture::ReadRdp(std::vector<uint8_t>& nv12) {
  if (!IsBound()) return DXGI_ERROR_ACCESS_LOST;
  const HDC screen = ::GetDC(nullptr);
  if (!screen) return E_FAIL;
  const int width = rdp_bounds_.right - rdp_bounds_.left;
  const int height = rdp_bounds_.bottom - rdp_bounds_.top;
  BOOL copied;
  if (width == rdp_size_.width && height == rdp_size_.height) {
    copied = ::BitBlt(rdp_memory_, 0, 0, width, height, screen,
                      rdp_bounds_.left, rdp_bounds_.top, SRCCOPY | CAPTUREBLT);
  } else {
    ::SetStretchBltMode(rdp_memory_, HALFTONE);
    ::SetBrushOrgEx(rdp_memory_, 0, 0, nullptr);
    copied = ::StretchBlt(rdp_memory_, 0, 0, rdp_size_.width, rdp_size_.height,
                          screen, rdp_bounds_.left, rdp_bounds_.top, width,
                          height, SRCCOPY | CAPTUREBLT);
  }
  ::ReleaseDC(nullptr, screen);
  if (!copied || !::GdiFlush() || !IsBound()) return DXGI_ERROR_ACCESS_LOST;
  D3D11_MAPPED_SUBRESOURCE mapped{};
  mapped.pData = rdp_bits_;
  mapped.RowPitch = static_cast<UINT>(rdp_size_.width * 4);
  ConvertToNv12(mapped, rdp_size_.width, rdp_size_.height,
                 DXGI_MODE_ROTATION_IDENTITY, nv12, size_);
  return S_OK;
}

HRESULT Capture::Open(const wchar_t* source, const wchar_t* target,
                      std::optional<FrameSize> limit) {
  source_ = source;
  target_ = target;
  rdp_ = ::GetSystemMetrics(SM_REMOTESESSION) != 0;
  if (rdp_) return OpenRdp(limit);
  if (!HasActiveBinding(source, target)) return DXGI_ERROR_NOT_FOUND;

  HRESULT hr = CreateDXGIFactory1(IID_PPV_ARGS(&factory_));
  if (FAILED(hr)) return hr;
  ComPtr<IDXGIAdapter1> selected_adapter;
  for (UINT adapter_index = 0;; ++adapter_index) {
    ComPtr<IDXGIAdapter1> adapter;
    hr = factory_->EnumAdapters1(adapter_index, &adapter);
    if (hr == DXGI_ERROR_NOT_FOUND) break;
    if (FAILED(hr)) return hr;
    for (UINT output_index = 0;; ++output_index) {
      ComPtr<IDXGIOutput> output;
      hr = adapter->EnumOutputs(output_index, &output);
      if (hr == DXGI_ERROR_NOT_FOUND) break;
      if (FAILED(hr)) return hr;
      DXGI_OUTPUT_DESC desc{};
      hr = output->GetDesc(&desc);
      if (FAILED(hr)) return hr;
      if (desc.AttachedToDesktop && SameName(source, desc.DeviceName)) {
        if (output_) return DXGI_ERROR_NOT_CURRENTLY_AVAILABLE;
        hr = output.As(&output_);
        if (FAILED(hr)) return hr;
        selected_adapter = adapter;
        description_ = desc;
      }
    }
  }
  if (!IsBound()) return DXGI_ERROR_ACCESS_LOST;

  ComPtr<ID3D11Device> device;
  hr = D3D11CreateDevice(selected_adapter.Get(), D3D_DRIVER_TYPE_UNKNOWN, nullptr,
                         D3D11_CREATE_DEVICE_BGRA_SUPPORT, nullptr, 0,
                         D3D11_SDK_VERSION, &device, nullptr, &context_);
  if (FAILED(hr)) return hr;
  if (!IsBound()) return DXGI_ERROR_ACCESS_LOST;
  hr = output_->DuplicateOutput(device.Get(), &duplication_);
  if (FAILED(hr)) return hr;

  const auto& rect = description_.DesktopCoordinates;
  const LONG width = rect.right - rect.left, height = rect.bottom - rect.top;
  if (width <= 0 || height <= 0 || width > D3D11_REQ_TEXTURE2D_U_OR_V_DIMENSION ||
      height > D3D11_REQ_TEXTURE2D_U_OR_V_DIMENSION ||
      description_.Rotation < DXGI_MODE_ROTATION_IDENTITY ||
      description_.Rotation > DXGI_MODE_ROTATION_ROTATE270) {
    return DXGI_ERROR_UNSUPPORTED;
  }
  if (limit) size_ = FitFrame(width, height, *limit);
  const bool sideways = description_.Rotation == DXGI_MODE_ROTATION_ROTATE90 ||
                        description_.Rotation == DXGI_MODE_ROTATION_ROTATE270;
  staging_desc_.Width = static_cast<UINT>(sideways ? height : width);
  staging_desc_.Height = static_cast<UINT>(sideways ? width : height);
  staging_desc_.MipLevels = 1;
  staging_desc_.ArraySize = 1;
  staging_desc_.Format = DXGI_FORMAT_B8G8R8A8_UNORM;
  staging_desc_.SampleDesc.Count = 1;
  staging_desc_.Usage = D3D11_USAGE_STAGING;
  staging_desc_.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
  return device->CreateTexture2D(&staging_desc_, nullptr, &staging_);
}

bool Capture::IsBound() const {
  if (rdp_) {
    const auto bounds = screen_displays::ReadRdpBounds(source_, target_);
    return bounds && ::EqualRect(&rdp_bounds_, &*bounds);
  }
  if (::GetSystemMetrics(SM_REMOTESESSION)) return false;
  DXGI_OUTPUT_DESC current{};
  return output_ && factory_->IsCurrent() && SUCCEEDED(output_->GetDesc(&current)) &&
         current.AttachedToDesktop && SameName(source_.c_str(), current.DeviceName) &&
         current.Monitor && current.Monitor == description_.Monitor &&
         current.Rotation == description_.Rotation &&
         EqualRect(&current.DesktopCoordinates, &description_.DesktopCoordinates) &&
         HasActiveBinding(source_.c_str(), target_.c_str());
}

bool Capture::UpdatePointer(const DXGI_OUTDUPL_FRAME_INFO& info) {
  const bool was_visible = pointer_position_.Visible && !pointer_bytes_.empty();
  const POINT previous = pointer_position_.Position;
  if (info.LastMouseUpdateTime.QuadPart) {
    pointer_position_ = info.PointerPosition;
  }
  if (info.PointerShapeBufferSize) {
    constexpr UINT kMaxPointerBytes = 1024 * 1024;
    const UINT size = info.PointerShapeBufferSize;
    pointer_bytes_.clear();
    if (size <= kMaxPointerBytes) {
      pointer_bytes_.resize(size);
      UINT written = 0;
      if (FAILED(duplication_->GetFramePointerShape(
              size, pointer_bytes_.data(), &written, &pointer_shape_)) ||
          written > size || !ValidPointerShape(pointer_shape_, written)) {
        pointer_bytes_.clear();
      } else {
        pointer_bytes_.resize(written);
      }
    }
  }
  const bool visible = pointer_position_.Visible && !pointer_bytes_.empty();
  return was_visible != visible ||
         (visible && (info.PointerShapeBufferSize ||
                      previous.x != pointer_position_.Position.x ||
                      previous.y != pointer_position_.Position.y));
}

HRESULT Capture::Read(std::vector<uint8_t>& nv12) {
  nv12.clear();
  if (rdp_) return ReadRdp(nv12);
  DXGI_OUTDUPL_FRAME_INFO info{};
  ComPtr<IDXGIResource> resource;
  HRESULT hr = duplication_->AcquireNextFrame(0, &info, &resource);
  if (hr == DXGI_ERROR_WAIT_TIMEOUT) return S_OK;
  if (FAILED(hr)) return hr;
  const HRESULT capture_hr = [&] {
    const bool pointer_changed = UpdatePointer(info);
    if (first_frame_ || info.LastPresentTime.QuadPart) {
      ComPtr<ID3D11Texture2D> texture;
      const HRESULT result = resource.As(&texture);
      if (FAILED(result)) return result;
      D3D11_TEXTURE2D_DESC desc{};
      texture->GetDesc(&desc);
      if (desc.Width != staging_desc_.Width || desc.Height != staging_desc_.Height ||
          desc.Format != staging_desc_.Format || desc.SampleDesc.Count != 1 ||
          desc.SampleDesc.Quality != 0 || desc.MipLevels != 1 || desc.ArraySize != 1) {
        return DXGI_ERROR_ACCESS_LOST;
      }
      context_->CopyResource(staging_.Get(), texture.Get());
    } else if (!pointer_changed) {
      return S_OK;
    }

    // Keep the staging texture free of overlays so a move or hide erases the
    // old pointer without requiring a desktop redraw.
    D3D11_MAPPED_SUBRESOURCE mapped{};
    const HRESULT result = context_->Map(staging_.Get(), 0, D3D11_MAP_READ, 0, &mapped);
    if (FAILED(result)) return result;
    const auto& rect = description_.DesktopCoordinates;
    const bool draw_pointer = pointer_position_.Visible && !pointer_bytes_.empty();
    ConvertToNv12(mapped, rect.right - rect.left, rect.bottom - rect.top,
                   description_.Rotation, nv12, size_,
                   draw_pointer ? &pointer_position_ : nullptr, &pointer_shape_,
                   pointer_bytes_.data());
    context_->Unmap(staging_.Get(), 0);
    first_frame_ = false;
    return S_OK;
  }();
  hr = duplication_->ReleaseFrame();
  return FAILED(capture_hr) ? capture_hr : hr;
}

}  // namespace screen_preview
