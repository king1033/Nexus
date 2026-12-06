add_executable(nexus-screen-preview
  "main.cpp"
  "dxgi_capture.cpp"
  "mf_h264_encoder.cpp"
)
apply_standard_settings(nexus-screen-preview)
target_compile_options(nexus-screen-preview PRIVATE /utf-8)
target_compile_definitions(nexus-screen-preview PRIVATE WIN32_LEAN_AND_MEAN
  NOMINMAX _WIN32_WINNT=0x0A00)
target_link_libraries(nexus-screen-preview PRIVATE
  d3d11 dxgi mfplat mfuuid wmcodecdspuuid strmiids ole32 user32 wtsapi32 gdi32)
