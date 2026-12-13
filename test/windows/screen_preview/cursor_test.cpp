#include "../../../windows/screen_preview/dxgi_capture.cpp"

#include <cstdio>

namespace {
using namespace screen_preview;

bool ShapePixels() {
  DXGI_OUTDUPL_POINTER_SHAPE_INFO shape{
      DXGI_OUTDUPL_POINTER_SHAPE_TYPE_MONOCHROME, 4, 2, 1, {}};
  constexpr uint8_t masks[]{0x30, 0x50};
  if (!ValidPointerShape(shape, sizeof(masks))) return false;
  const Bgr expected[]{{0, 0, 0}, {255, 255, 255}, {10, 20, 30},
                       {245, 235, 225}};
  for (int x = 0; x < 4; ++x) {
    Bgr pixel{10, 20, 30};
    BlendPointer(pixel, shape, masks, x, 0);
    if (pixel != expected[x]) return false;
  }
  shape.Width = 9;
  if (ValidPointerShape(shape, sizeof(masks))) return false;
  shape.Width = 4;
  shape.Height = 1;
  if (ValidPointerShape(shape, sizeof(masks))) return false;

  shape = {DXGI_OUTDUPL_POINTER_SHAPE_TYPE_COLOR, 3, 1, 16, {}};
  constexpr uint8_t colors[]{1, 2, 3, 0, 210, 220, 230, 128,
                             7, 8, 9, 255, 0, 0, 0, 0};
  if (!ValidPointerShape(shape, sizeof(colors)) ||
      ValidPointerShape(shape, sizeof(colors) - 1)) return false;
  const Bgr color_expected[]{{10, 20, 30}, {110, 120, 130}, {7, 8, 9}};
  for (int x = 0; x < 3; ++x) {
    Bgr pixel{10, 20, 30};
    BlendPointer(pixel, shape, colors, x, 0);
    if (pixel != color_expected[x]) return false;
  }
  shape.Type = DXGI_OUTDUPL_POINTER_SHAPE_TYPE_MASKED_COLOR;
  Bgr pixel{10, 20, 30};
  BlendPointer(pixel, shape, colors, 0, 0);
  if (pixel != Bgr{1, 2, 3}) return false;
  BlendPointer(pixel, shape, colors, 2, 0);
  return pixel == Bgr{6, 10, 10};
}

bool FramePixels() {
  // 8 x 4 desktop, stored in a 4 x 8 texture. Its background is uniform.
  std::array<uint8_t, 8 * 4 * 4> bgra;
  bgra.fill(64);
  D3D11_MAPPED_SUBRESOURCE mapped{bgra.data(), 4 * 4, 0};
  const DXGI_OUTDUPL_POINTER_SHAPE_INFO shape{
      DXGI_OUTDUPL_POINTER_SHAPE_TYPE_COLOR, 2, 2, 8, {1, 1}};
  std::array<uint8_t, 16> pointer_bytes;
  pointer_bytes.fill(255);
  std::vector<uint8_t> frame;
  DXGI_OUTDUPL_POINTER_POSITION pointer{{-1, 1}, TRUE};
  const auto render = [&](const DXGI_OUTDUPL_POINTER_POSITION* position) {
    ConvertToNv12(mapped, 8, 4, DXGI_MODE_ROTATION_ROTATE90, frame, FrameSize{}, position,
                  &shape, pointer_bytes.data());
  };
  const auto y = [&](int x, int row) { return frame[row * FrameSize{}.width + x]; };
  render(&pointer);
  if (frame.size() != FrameSize{}.nv12_bytes() || y(0, 0) != 16 || y(0, 100) != 235 ||
      y(79, 100) != 235 || y(80, 100) != 71) return false;
  pointer.Position = {7, 3};
  render(&pointer);
  if (y(0, 100) != 71 || y(559, 300) != 71 || y(560, 300) != 235 ||
      y(639, 339) != 235 || y(639, 340) != 16) return false;
  render(nullptr);
  return y(639, 339) == 71 && y(0, 100) == 71;
}
}  // namespace

int main() {
  if (!ShapePixels()) {
    std::fputs("pointer shape validation or blending failed\n", stderr);
    return 1;
  }
  if (!FramePixels()) {
    std::fputs("pointer mapping, clipping, move or hide failed\n", stderr);
    return 1;
  }
}
