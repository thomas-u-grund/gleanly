cmake_minimum_required(VERSION 3.21)

# Must come before project().
set(CMAKE_OSX_ARCHITECTURES "arm64;x86_64" CACHE STRING "macOS architectures")
set(CMAKE_OSX_DEPLOYMENT_TARGET "11.0" CACHE STRING "oldest macOS")

project(gleanly LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded")  # no runtime DLL to install
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

if(WIN32)
  set(PLATFORM windows)
  set(SYSTEM STWIN32)
elseif(APPLE)
  set(PLATFORM macos)
  set(SYSTEM APPLEMAC)
else()
  set(PLATFORM unix)
  set(SYSTEM OPUNIX)
endif()

# StataCorp's stplugin.c has to be compiled as C++ under MSVC.
if(MSVC)
  set_source_files_properties(native/spi/stplugin.c PROPERTIES LANGUAGE CXX)
  add_compile_options(/utf-8)
endif()

# the social networks: one C file
add_library(gly_json MODULE native/json/gleanly_json.c native/spi/stplugin.c)
# documents, reviews, speeches, news
add_library(gly_docs MODULE native/posts/plugin.cpp native/posts/social.cpp native/posts/mapped.cpp
  native/posts/records.cpp native/posts/convert.cpp native/posts/utf8.cpp native/spi/stplugin.c)
target_include_directories(gly_docs PRIVATE native/posts native/posts/include native/third_party/nlohmann)

foreach(plugin gly_json gly_docs)
  target_include_directories(${plugin} PRIVATE native/spi)
  target_compile_definitions(${plugin} PRIVATE SYSTEM=${SYSTEM})
  # the platform is part of the file name because net install puts all files into one folder
  set_target_properties(${plugin} PROPERTIES PREFIX "" OUTPUT_NAME ${plugin}_${PLATFORM} SUFFIX ".plugin"
    LIBRARY_OUTPUT_DIRECTORY "$<1:${CMAKE_CURRENT_SOURCE_DIR}/lib/plugins/${PLATFORM}>")
  if(APPLE)
    add_custom_command(TARGET ${plugin} POST_BUILD COMMAND codesign --force -s - $<TARGET_FILE:${plugin}>)
  elseif(NOT WIN32)
    target_link_options(${plugin} PRIVATE -static-libstdc++ -static-libgcc)
  endif()
endforeach()
