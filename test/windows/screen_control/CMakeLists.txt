cmake_minimum_required(VERSION 3.14)
project(NexusScreenControlTests LANGUAGES CXX)

enable_testing()
add_executable(screen-control-test controller_test.cpp)
target_compile_features(screen-control-test PRIVATE cxx_std_17)
target_compile_options(screen-control-test PRIVATE /W4 /WX /utf-8)
target_compile_definitions(screen-control-test PRIVATE UNICODE _UNICODE
  WIN32_LEAN_AND_MEAN NOMINMAX _WIN32_WINNT=0x0A00)
target_include_directories(screen-control-test PRIVATE ../../../windows/runner)
target_link_libraries(screen-control-test PRIVATE user32)
add_test(NAME screen-control COMMAND screen-control-test)
