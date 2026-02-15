include(cmake/SystemLink.cmake)
include(cmake/LibFuzzer.cmake)
include(CMakeDependentOption)
include(CheckCXXCompilerFlag)


include(CheckCXXSourceCompiles)


macro(cppstudio_supports_sanitizers)
  # Emscripten doesn't support sanitizers
  if(EMSCRIPTEN)
    set(SUPPORTS_UBSAN OFF)
    set(SUPPORTS_ASAN OFF)
  elseif((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND NOT WIN32)

    message(STATUS "Sanity checking UndefinedBehaviorSanitizer, it should be supported on this platform")
    set(TEST_PROGRAM "int main() { return 0; }")

    # Check if UndefinedBehaviorSanitizer works at link time
    set(CMAKE_REQUIRED_FLAGS "-fsanitize=undefined")
    set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=undefined")
    check_cxx_source_compiles("${TEST_PROGRAM}" HAS_UBSAN_LINK_SUPPORT)

    if(HAS_UBSAN_LINK_SUPPORT)
      message(STATUS "UndefinedBehaviorSanitizer is supported at both compile and link time.")
      set(SUPPORTS_UBSAN ON)
    else()
      message(WARNING "UndefinedBehaviorSanitizer is NOT supported at link time.")
      set(SUPPORTS_UBSAN OFF)
    endif()
  else()
    set(SUPPORTS_UBSAN OFF)
  endif()

  if((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND WIN32)
    set(SUPPORTS_ASAN OFF)
  else()
    if (NOT WIN32)
      message(STATUS "Sanity checking AddressSanitizer, it should be supported on this platform")
      set(TEST_PROGRAM "int main() { return 0; }")

      # Check if AddressSanitizer works at link time
      set(CMAKE_REQUIRED_FLAGS "-fsanitize=address")
      set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=address")
      check_cxx_source_compiles("${TEST_PROGRAM}" HAS_ASAN_LINK_SUPPORT)

      if(HAS_ASAN_LINK_SUPPORT)
        message(STATUS "AddressSanitizer is supported at both compile and link time.")
        set(SUPPORTS_ASAN ON)
      else()
        message(WARNING "AddressSanitizer is NOT supported at link time.")
        set(SUPPORTS_ASAN OFF)
      endif()
    else()
      set(SUPPORTS_ASAN ON)
    endif()
  endif()
endmacro()

macro(cppstudio_setup_options)
  option(cppstudio_ENABLE_HARDENING "Enable hardening" ON)
  option(cppstudio_ENABLE_COVERAGE "Enable coverage reporting" OFF)
  cmake_dependent_option(
    cppstudio_ENABLE_GLOBAL_HARDENING
    "Attempt to push hardening options to built dependencies"
    ON
    cppstudio_ENABLE_HARDENING
    OFF)

  cppstudio_supports_sanitizers()

  if(NOT PROJECT_IS_TOP_LEVEL OR cppstudio_PACKAGING_MAINTAINER_MODE)
    option(cppstudio_ENABLE_IPO "Enable IPO/LTO" OFF)
    option(cppstudio_WARNINGS_AS_ERRORS "Treat Warnings As Errors" OFF)
    option(cppstudio_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" OFF)
    option(cppstudio_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(cppstudio_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" OFF)
    option(cppstudio_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(cppstudio_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(cppstudio_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(cppstudio_ENABLE_CLANG_TIDY "Enable clang-tidy" OFF)
    option(cppstudio_ENABLE_CPPCHECK "Enable cpp-check analysis" OFF)
    option(cppstudio_ENABLE_PCH "Enable precompiled headers" OFF)
    option(cppstudio_ENABLE_CACHE "Enable ccache" OFF)
  else()
    option(cppstudio_ENABLE_IPO "Enable IPO/LTO" ON)
    option(cppstudio_WARNINGS_AS_ERRORS "Treat Warnings As Errors" ON)
    option(cppstudio_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" ${SUPPORTS_ASAN})
    option(cppstudio_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(cppstudio_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" ${SUPPORTS_UBSAN})
    option(cppstudio_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(cppstudio_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(cppstudio_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(cppstudio_ENABLE_CLANG_TIDY "Enable clang-tidy" ON)
    option(cppstudio_ENABLE_CPPCHECK "Enable cpp-check analysis" ON)
    option(cppstudio_ENABLE_PCH "Enable precompiled headers" OFF)
    option(cppstudio_ENABLE_CACHE "Enable ccache" ON)
  endif()

  if(NOT PROJECT_IS_TOP_LEVEL)
    mark_as_advanced(
      cppstudio_ENABLE_IPO
      cppstudio_WARNINGS_AS_ERRORS
      cppstudio_ENABLE_SANITIZER_ADDRESS
      cppstudio_ENABLE_SANITIZER_LEAK
      cppstudio_ENABLE_SANITIZER_UNDEFINED
      cppstudio_ENABLE_SANITIZER_THREAD
      cppstudio_ENABLE_SANITIZER_MEMORY
      cppstudio_ENABLE_UNITY_BUILD
      cppstudio_ENABLE_CLANG_TIDY
      cppstudio_ENABLE_CPPCHECK
      cppstudio_ENABLE_COVERAGE
      cppstudio_ENABLE_PCH
      cppstudio_ENABLE_CACHE)
  endif()

  cppstudio_check_libfuzzer_support(LIBFUZZER_SUPPORTED)
  if(LIBFUZZER_SUPPORTED AND (cppstudio_ENABLE_SANITIZER_ADDRESS OR cppstudio_ENABLE_SANITIZER_THREAD OR cppstudio_ENABLE_SANITIZER_UNDEFINED))
    set(DEFAULT_FUZZER ON)
  else()
    set(DEFAULT_FUZZER OFF)
  endif()

  option(cppstudio_BUILD_FUZZ_TESTS "Enable fuzz testing executable" ${DEFAULT_FUZZER})

endmacro()

macro(cppstudio_global_options)
  if(cppstudio_ENABLE_IPO)
    include(cmake/InterproceduralOptimization.cmake)
    cppstudio_enable_ipo()
  endif()

  cppstudio_supports_sanitizers()

  if(cppstudio_ENABLE_HARDENING AND cppstudio_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR cppstudio_ENABLE_SANITIZER_UNDEFINED
       OR cppstudio_ENABLE_SANITIZER_ADDRESS
       OR cppstudio_ENABLE_SANITIZER_THREAD
       OR cppstudio_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    message("${cppstudio_ENABLE_HARDENING} ${ENABLE_UBSAN_MINIMAL_RUNTIME} ${cppstudio_ENABLE_SANITIZER_UNDEFINED}")
    cppstudio_enable_hardening(cppstudio_options ON ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()
endmacro()

macro(cppstudio_local_options)
  if(PROJECT_IS_TOP_LEVEL)
    include(cmake/StandardProjectSettings.cmake)
  endif()

  add_library(cppstudio_warnings INTERFACE)
  add_library(cppstudio_options INTERFACE)

  include(cmake/CompilerWarnings.cmake)
  cppstudio_set_project_warnings(
    cppstudio_warnings
    ${cppstudio_WARNINGS_AS_ERRORS}
    ""
    ""
    ""
    "")

  include(cmake/Linker.cmake)
  # Must configure each target with linker options, we're avoiding setting it globally for now

  if(NOT EMSCRIPTEN)
    include(cmake/Sanitizers.cmake)
    cppstudio_enable_sanitizers(
      cppstudio_options
      ${cppstudio_ENABLE_SANITIZER_ADDRESS}
      ${cppstudio_ENABLE_SANITIZER_LEAK}
      ${cppstudio_ENABLE_SANITIZER_UNDEFINED}
      ${cppstudio_ENABLE_SANITIZER_THREAD}
      ${cppstudio_ENABLE_SANITIZER_MEMORY})
  endif()

  set_target_properties(cppstudio_options PROPERTIES UNITY_BUILD ${cppstudio_ENABLE_UNITY_BUILD})

  if(cppstudio_ENABLE_PCH)
    target_precompile_headers(
      cppstudio_options
      INTERFACE
      <vector>
      <string>
      <utility>)
  endif()

  if(cppstudio_ENABLE_CACHE)
    include(cmake/Cache.cmake)
    cppstudio_enable_cache()
  endif()

  include(cmake/StaticAnalyzers.cmake)
  if(cppstudio_ENABLE_CLANG_TIDY)
    cppstudio_enable_clang_tidy(cppstudio_options ${cppstudio_WARNINGS_AS_ERRORS})
  endif()

  if(cppstudio_ENABLE_CPPCHECK)
    cppstudio_enable_cppcheck(${cppstudio_WARNINGS_AS_ERRORS} "" # override cppcheck options
    )
  endif()

  if(cppstudio_ENABLE_COVERAGE)
    include(cmake/Tests.cmake)
    cppstudio_enable_coverage(cppstudio_options)
  endif()

  if(cppstudio_WARNINGS_AS_ERRORS)
    check_cxx_compiler_flag("-Wl,--fatal-warnings" LINKER_FATAL_WARNINGS)
    if(LINKER_FATAL_WARNINGS)
      # This is not working consistently, so disabling for now
      # target_link_options(cppstudio_options INTERFACE -Wl,--fatal-warnings)
    endif()
  endif()

  if(cppstudio_ENABLE_HARDENING AND NOT cppstudio_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR cppstudio_ENABLE_SANITIZER_UNDEFINED
       OR cppstudio_ENABLE_SANITIZER_ADDRESS
       OR cppstudio_ENABLE_SANITIZER_THREAD
       OR cppstudio_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    cppstudio_enable_hardening(cppstudio_options OFF ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()

endmacro()
