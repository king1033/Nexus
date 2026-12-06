add_executable(nexus-virtual-display main.cpp)
# The administrator runs this outside the application's runtime bundle.
set_property(TARGET nexus-virtual-display PROPERTY MSVC_RUNTIME_LIBRARY
  "MultiThreaded$<$<CONFIG:Debug>:Debug>")
target_compile_features(nexus-virtual-display PRIVATE cxx_std_17)
target_compile_options(nexus-virtual-display PRIVATE /W4 /WX /utf-8)
target_compile_definitions(nexus-virtual-display PRIVATE UNICODE _UNICODE
  WIN32_LEAN_AND_MEAN NOMINMAX _WIN32_WINNT=0x0A00)
target_include_directories(nexus-virtual-display PRIVATE "../runner")
target_link_libraries(nexus-virtual-display PRIVATE advapi32 cfgmgr32 user32 wtsapi32)
