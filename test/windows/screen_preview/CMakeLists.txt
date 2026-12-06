cmake_minimum_required(VERSION 3.14)
project(NexusScreenPreviewTests LANGUAGES CXX)

enable_testing()
add_executable(screen-preview-cursor-test cursor_test.cpp)
target_compile_features(screen-preview-cursor-test PRIVATE cxx_std_17)
target_compile_options(screen-preview-cursor-test PRIVATE /W4 /WX /utf-8)
target_compile_definitions(screen-preview-cursor-test PRIVATE UNICODE _UNICODE
  WIN32_LEAN_AND_MEAN NOMINMAX _WIN32_WINNT=0x0A00)
target_link_libraries(screen-preview-cursor-test PRIVATE d3d11 dxgi user32 wtsapi32 gdi32)
add_test(NAME screen-preview-cursor COMMAND screen-preview-cursor-test)

add_executable(screen-preview-rdp-test rdp_test.cpp)
target_compile_features(screen-preview-rdp-test PRIVATE cxx_std_17)
target_compile_options(screen-preview-rdp-test PRIVATE /W4 /WX /utf-8)
target_compile_definitions(screen-preview-rdp-test PRIVATE UNICODE _UNICODE
  WIN32_LEAN_AND_MEAN NOMINMAX _WIN32_WINNT=0x0A00)
target_link_libraries(screen-preview-rdp-test PRIVATE d3d11 dxgi user32 wtsapi32 gdi32)
add_test(NAME screen-preview-rdp COMMAND screen-preview-rdp-test)
