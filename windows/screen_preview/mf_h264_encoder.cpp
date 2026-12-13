#include "preview.h"

#include <codecapi.h>
#include <mferror.h>
#include <wmcodecdsp.h>

#include <algorithm>
#include <cstring>

namespace screen_preview {
namespace {

using Microsoft::WRL::ComPtr;

constexpr uint8_t kIdr = 1;
constexpr uint8_t kConfig = 2;

void SetCodecUInt(ICodecAPI* codec, const GUID& key, ULONG value) {
  VARIANT setting{};
  setting.vt = VT_UI4;
  setting.ulVal = value;
  codec->SetValue(&key, &setting);
}

HRESULT MakeVideoType(REFGUID subtype, FrameSize size, int fps,
                      IMFMediaType** type) {
  ComPtr<IMFMediaType> media;
  HRESULT hr = MFCreateMediaType(&media);
  if (FAILED(hr) || FAILED(hr = media->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video)) ||
      FAILED(hr = media->SetGUID(MF_MT_SUBTYPE, subtype)) ||
      FAILED(hr = media->SetUINT32(MF_MT_INTERLACE_MODE, MFVideoInterlace_Progressive)) ||
      FAILED(hr = MFSetAttributeSize(media.Get(), MF_MT_FRAME_SIZE, size.width, size.height)) ||
      FAILED(hr = MFSetAttributeRatio(media.Get(), MF_MT_FRAME_RATE, fps, 1)) ||
      FAILED(hr = MFSetAttributeRatio(media.Get(), MF_MT_PIXEL_ASPECT_RATIO, 1, 1))) {
    return hr;
  }
  *type = media.Detach();
  return S_OK;
}

// Scans for Annex B prefixes and returns the offset of the prefix and header.
struct Nal {
  size_t prefix;
  size_t header;
};

Nal FindNal(const std::vector<uint8_t>& data, size_t from) {
  for (size_t i = from; i + 2 < data.size(); ++i) {
    if (data[i] != 0 || data[i + 1] != 0) continue;
    if (data[i + 2] == 1) return {i, i + 3};
    if (i + 3 < data.size() && data[i + 2] == 0 && data[i + 3] == 1) {
      return {i, i + 4};
    }
  }
  return {data.size(), data.size()};
}

constexpr uint8_t kHasSps = 4;
constexpr uint8_t kHasPps = 8;

uint8_t InspectAnnexB(const std::vector<uint8_t>& data, std::vector<uint8_t>& sps,
                      std::vector<uint8_t>& pps, bool& valid) {
  Nal nal = FindNal(data, 0);
  valid = nal.header < data.size() &&
          std::all_of(data.data(), data.data() + nal.prefix,
                      [](uint8_t byte) { return byte == 0; });
  if (!valid) return 0;
  uint8_t observed = 0;
  for (; nal.header < data.size();) {
    const Nal next = FindNal(data, nal.header + 1);
    const uint8_t kind = data[nal.header] & 31;
    if (kind == 7) {
      observed |= kHasSps;
      sps.assign(data.data() + nal.prefix, data.data() + next.prefix);
    } else if (kind == 8) {
      observed |= kHasPps;
      pps.assign(data.data() + nal.prefix, data.data() + next.prefix);
    } else if (kind == 5) {
      observed |= kIdr;
    }
    nal = next;
  }
  return observed;
}

}  // namespace

HRESULT Encoder::Open(FrameSize size, int fps, int bitrate_kbps) {
  size_ = size;
  fps_ = fps;
  const auto bitrate = static_cast<UINT32>(bitrate_kbps) * 1000;
  // Select the inbox synchronous encoder. Driver MFTs can buffer asynchronously
  // or require a proprietary surface, neither of which the pull pipe needs.
  HRESULT hr = CoCreateInstance(CLSID_CMSH264EncoderMFT, nullptr,
                                CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&encoder_));
  if (FAILED(hr)) return hr;
  ComPtr<ICodecAPI> codec;
  hr = encoder_.As(&codec);
  if (FAILED(hr)) return hr;
  VARIANT low_latency{};
  low_latency.vt = VT_BOOL;
  low_latency.boolVal = VARIANT_TRUE;
  hr = codec->SetValue(&CODECAPI_AVLowLatencyMode, &low_latency);
  if (FAILED(hr)) return hr;
  SetCodecUInt(codec.Get(), CODECAPI_AVEncCommonRateControlMode,
               eAVEncCommonRateControlMode_CBR);
  SetCodecUInt(codec.Get(), CODECAPI_AVEncNumWorkerThreads, 1);
  SetCodecUInt(codec.Get(), CODECAPI_AVEncMPVGOPSize, 2 * fps);

  ComPtr<IMFMediaType> output;
  hr = MakeVideoType(MFVideoFormat_H264, size, fps, &output);
  if (FAILED(hr)) return hr;
  hr = output->SetUINT32(MF_MT_AVG_BITRATE, bitrate);
  if (FAILED(hr)) return hr;
  hr = output->SetUINT32(MF_MT_MPEG2_PROFILE, eAVEncH264VProfile_Base);
  if (FAILED(hr)) return hr;
  hr = encoder_->SetOutputType(0, output.Get(), 0);
  if (FAILED(hr)) return hr;

  ComPtr<IMFMediaType> input;
  hr = MakeVideoType(MFVideoFormat_NV12, size, fps, &input);
  if (FAILED(hr)) return hr;
  hr = encoder_->SetInputType(0, input.Get(), 0);
  if (FAILED(hr)) return hr;

  SetCodecUInt(codec.Get(), CODECAPI_AVEncCommonMeanBitRate, bitrate);

  // Some MFT versions expose parameter sets on the media type before they
  // appear in the stream. Keep them available for the first IDR.
  ComPtr<IMFMediaType> configured;
  UINT32 header_size = 0;
  if (SUCCEEDED(encoder_->GetOutputCurrentType(0, &configured)) &&
      SUCCEEDED(configured->GetBlobSize(MF_MT_MPEG_SEQUENCE_HEADER, &header_size)) &&
      header_size > 0 && header_size <= kMaxPayload) {
    std::vector<uint8_t> header(header_size);
    if (SUCCEEDED(configured->GetBlob(MF_MT_MPEG_SEQUENCE_HEADER, header.data(),
                                     header_size, nullptr))) {
      bool valid = false;
      InspectAnnexB(header, sps_, pps_, valid);
    }
  }

  hr = encoder_->GetOutputStreamInfo(0, &output_info_);
  if (FAILED(hr)) return hr;
  hr = encoder_->ProcessMessage(MFT_MESSAGE_NOTIFY_BEGIN_STREAMING, 0);
  if (FAILED(hr)) return hr;
  return encoder_->ProcessMessage(MFT_MESSAGE_NOTIFY_START_OF_STREAM, 0);
}

HRESULT Encoder::Submit(const std::vector<uint8_t>& nv12, int64_t timestamp_ms) {
  if (nv12.size() != size_.nv12_bytes()) return E_INVALIDARG;
  ComPtr<IMFSample> sample;
  HRESULT hr = MFCreateSample(&sample);
  if (FAILED(hr)) return hr;
  ComPtr<IMFMediaBuffer> buffer;
  hr = MFCreateMemoryBuffer(static_cast<DWORD>(nv12.size()), &buffer);
  if (FAILED(hr)) return hr;
  BYTE* destination = nullptr;
  hr = buffer->Lock(&destination, nullptr, nullptr);
  if (FAILED(hr)) return hr;
  std::memcpy(destination, nv12.data(), nv12.size());
  hr = buffer->Unlock();
  if (FAILED(hr) || FAILED(hr = buffer->SetCurrentLength(static_cast<DWORD>(nv12.size()))) ||
      FAILED(hr = sample->AddBuffer(buffer.Get())) ||
      FAILED(hr = sample->SetSampleTime(timestamp_ms * 10000)) ||
      FAILED(hr = sample->SetSampleDuration(10000000 / fps_))) {
    return hr;
  }
  return encoder_->ProcessInput(0, sample.Get(), 0);
}

HRESULT Encoder::Read(EncodedFrame& frame) {
  frame.payload.clear();
  frame.flags = 0;
  ComPtr<IMFSample> sample;
  if (!(output_info_.dwFlags & MFT_OUTPUT_STREAM_PROVIDES_SAMPLES)) {
    HRESULT hr = MFCreateSample(&sample);
    if (FAILED(hr)) return hr;
    ComPtr<IMFMediaBuffer> output;
    hr = MFCreateMemoryBuffer(std::max<DWORD>(output_info_.cbSize, static_cast<DWORD>(size_.pixels())), &output);
    if (FAILED(hr)) return hr;
    hr = sample->AddBuffer(output.Get());
    if (FAILED(hr)) return hr;
  }
  MFT_OUTPUT_DATA_BUFFER output{};
  output.pSample = sample.Get();
  DWORD status = 0;
  HRESULT hr = encoder_->ProcessOutput(0, 1, &output, &status);
  if (output.pEvents) output.pEvents->Release();
  if (output.pSample != sample.Get()) sample.Attach(output.pSample);
  if (hr == MF_E_TRANSFORM_NEED_MORE_INPUT) return S_OK;
  if (FAILED(hr)) return hr;
  if (!sample) return E_UNEXPECTED;

  LONGLONG sample_time = 0;
  hr = sample->GetSampleTime(&sample_time);
  if (FAILED(hr)) return hr;
  if (sample_time < 0) return E_UNEXPECTED;
  ComPtr<IMFMediaBuffer> buffer;
  hr = sample->ConvertToContiguousBuffer(&buffer);
  if (FAILED(hr)) return hr;
  BYTE* encoded = nullptr;
  DWORD length = 0;
  hr = buffer->Lock(&encoded, nullptr, &length);
  if (FAILED(hr)) return hr;
  if (length && length <= kMaxPayload) {
    frame.payload.assign(encoded, encoded + length);
  }
  hr = buffer->Unlock();
  if (FAILED(hr)) return hr;
  if (!length) return S_OK;

  bool valid_annex_b = false;
  const uint8_t observed = InspectAnnexB(frame.payload, sps_, pps_, valid_annex_b);
  if (!valid_annex_b) return MF_E_INVALID_STREAM_DATA;
  constexpr uint8_t kParameterSets = kHasSps | kHasPps;
  bool has_config = (observed & kParameterSets) == kParameterSets;
  frame.flags = observed & kIdr;
  if ((frame.flags & kIdr) && !has_config) {
    if (sps_.empty() || pps_.empty() ||
        sps_.size() + pps_.size() + frame.payload.size() > kMaxPayload) {
      return MF_E_INVALID_STREAM_DATA;
    }
    frame.payload.insert(frame.payload.begin(), pps_.begin(), pps_.end());
    frame.payload.insert(frame.payload.begin(), sps_.begin(), sps_.end());
    has_config = true;
  }
  if (has_config) frame.flags |= kConfig;
  if (!started_ && frame.flags != (kIdr | kConfig)) return MF_E_INVALID_STREAM_DATA;
  started_ = true;
  frame.timestamp_ms = static_cast<uint32_t>(sample_time / 10000);
  return S_OK;
}

}  // namespace screen_preview
