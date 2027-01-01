# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler builds the
# file in Tests/DiagnosticTests that TOOLCHAIN_TEST_FIXTURE names. It must report the error that the
# comment of each marked line names, and no other error. If a header has the name of the file, the
# compiler imports it. If the file imports SwiftUI, the compiler reads the SDK of the iOS Simulator.
foreach(input TOOLCHAIN_TEST_FIXTURE TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR
    TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run a check of marked errors.")
  endif()
endforeach()
if(NOT EXISTS "${TOOLCHAIN_TEST_FRAMEWORKS}/SwiftCompilerBridge.framework/SwiftCompilerBridge")
  message(FATAL_ERROR "TOOLCHAIN_TEST_FRAMEWORKS must name the packaged simulator frameworks.")
endif()
if(NOT EXISTS "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" OR NOT DEFINED TOOLCHAIN_TEST_ROOT)
  message(FATAL_ERROR "Set TOOLCHAIN_BOOTSTRAP_ROOT to the pinned Swift toolchain usr directory.")
endif()
set(TOOLCHAIN_PLATFORM simulator)
include("${TOOLCHAIN_SOURCE_DIR}/CMake/Inputs.cmake")
file(REMOVE_RECURSE "${TOOLCHAIN_TEST_ROOT}")
# The empty directory stands in for an Apple SDK, so the compile reads no SDK file.
set(sdk "${TOOLCHAIN_TEST_ROOT}/sdk")
set(target arm64-apple-ios26.0)
file(MAKE_DIRECTORY "${sdk}")
set(tool "${TOOLCHAIN_TEST_ROOT}/FrontendTool")
execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target "${TOOLCHAIN_COMPILER_HOST}"
  -Wall -Wextra -Werror -Wpedantic -I "${TOOLCHAIN_SOURCE_DIR}/Sources/CompilerBridge"
  "${TOOLCHAIN_SOURCE_DIR}/Tests/CompilerBridgeTests/FrontendTool.c"
  -F "${TOOLCHAIN_TEST_FRAMEWORKS}" -framework SwiftCompilerBridge
  "-Wl,-rpath,${TOOLCHAIN_TEST_FRAMEWORKS}" -o "${tool}" COMMAND_ERROR_IS_FATAL ANY)

set(fixture "${TOOLCHAIN_SOURCE_DIR}/Tests/DiagnosticTests/${TOOLCHAIN_TEST_FIXTURE}")
set(header "")
if(EXISTS "${fixture}.h")
  set(header -import-objc-header "${fixture}.h")
endif()
file(READ "${fixture}.swift" source)
if(source MATCHES "(^|\n)import SwiftUI\n")
  set(target "${target}-simulator")
  execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" --show-sdk-path
    OUTPUT_VARIABLE sdk OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
endif()
# A list in CMake drops empty elements unless each line has a character.
string(REPLACE ";" "," source "${source}")
string(REPLACE "\n" " ;" lines "${source}")
# Each error is expected twice. The frontend prints it, and the tool prints the copy that the bridge
# captured.
set(expected "")
set(number 0)
foreach(line IN LISTS lines)
  math(EXPR number "${number} + 1")
  if(line MATCHES "// (error: .*[^ ]) $")
    set(error "${number}: ${CMAKE_MATCH_1}")
    list(APPEND expected "${error}" "${error}")
  endif()
endforeach()
list(LENGTH expected count)
if(count EQUAL 0)
  message(FATAL_ERROR "The fixture has no error marks.")
endif()

execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
  -c "${fixture}.swift" ${header} -O
  -target "${target}" -sdk "${sdk}"
  -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" -parse-as-library -swift-version 6
  -disable-objc-attr-requires-foundation-module
  -module-name Fixture -module-cache-path "${TOOLCHAIN_TEST_ROOT}/module-cache"
  -diagnostic-style llvm -o "${TOOLCHAIN_TEST_ROOT}/Fixture.o"
  RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
string(REPLACE ";" "," lines "${diagnostics}")
string(REGEX MATCHALL "[^\n]*: error: [^\n]*" errors "${lines}")
# An error at another place keeps its whole line and so differs from every expected one.
list(TRANSFORM errors REPLACE " \\[#[A-Za-z]+\\] *$" "")
list(TRANSFORM errors REPLACE
  "^.*/${TOOLCHAIN_TEST_FIXTURE}\\.swift:([0-9]+):[0-9]+: (error: .*[^ ]) *$" "\\1: \\2")
list(SORT errors COMPARE NATURAL)
if(NOT status EQUAL 1 OR NOT errors STREQUAL expected)
  message(FATAL_ERROR "The compiler ended with ${status} and reported ${errors} instead of \
${expected}. ${diagnostics}")
endif()
message(STATUS "The compiler reports the marked errors of ${TOOLCHAIN_TEST_FIXTURE}.")
