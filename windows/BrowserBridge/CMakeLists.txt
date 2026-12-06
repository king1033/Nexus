cmake_minimum_required(VERSION 3.14)
project(browser_bridge LANGUAGES CXX)

# nexus-browser-host.exe, the browsers' native messaging host (host.cpp).
# It goes beside the Nexus executable with dev.nexus.browser.json, the manifest
# the browsers find it by: the installer's keys point there, and its "path", relative, is the host beside it.
add_executable(nexus-browser-host "host.cpp")
apply_standard_settings(nexus-browser-host)
target_compile_options(nexus-browser-host PRIVATE /utf-8)
target_compile_definitions(nexus-browser-host PRIVATE
  "NOMINMAX" "WIN32_LEAN_AND_MEAN" "_WIN32_WINNT=0x0600")
target_link_libraries(nexus-browser-host PRIVATE
  "ws2_32.lib" "shell32.lib" "ole32.lib")
