# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler builds a
# small Swift file for arm64 iOS with the standard library modules of the bootstrap release. The
# object must be an arm64 iOS object that defines the fixture's symbols. Its code must also equal
# the code that the bootstrap release writes for the same arguments. Both compilers come from the
# same Swift release sources.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the arm64 object check.")
  endif()
endforeach()
if(NOT EXISTS "${TOOLCHAIN_TEST_FRAMEWORKS}/SwiftCompilerBridge.framework/SwiftCompilerBridge")
  message(FATAL_ERROR "TOOLCHAIN_TEST_FRAMEWORKS must name the packaged simulator frameworks.")
endif()
if(NOT EXISTS "${TOOLCHAIN_BOOTSTRAP_ROOT}/bin/swift-frontend" OR NOT DEFINED TOOLCHAIN_TEST_ROOT)
  message(FATAL_ERROR "Set TOOLCHAIN_BOOTSTRAP_ROOT to the pinned Swift toolchain usr directory.")
endif()
set(TOOLCHAIN_PLATFORM simulator)
include("${TOOLCHAIN_SOURCE_DIR}/CMake/Inputs.cmake")
file(REMOVE_RECURSE "${TOOLCHAIN_TEST_ROOT}")
# The empty directory stands in for an Apple SDK, so the compile reads no SDK file.
file(MAKE_DIRECTORY "${TOOLCHAIN_TEST_ROOT}/sdk")
set(tool "${TOOLCHAIN_TEST_ROOT}/FrontendTool")
execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target "${TOOLCHAIN_COMPILER_HOST}"
  -Wall -Wextra -Werror -Wpedantic -I "${TOOLCHAIN_SOURCE_DIR}/Sources/CompilerBridge"
  "${TOOLCHAIN_SOURCE_DIR}/Tests/CompilerBridgeTests/FrontendTool.c"
  -F "${TOOLCHAIN_TEST_FRAMEWORKS}" -framework SwiftCompilerBridge
  "-Wl,-rpath,${TOOLCHAIN_TEST_FRAMEWORKS}" -o "${tool}" COMMAND_ERROR_IS_FATAL ANY)

set(arguments -c "${TOOLCHAIN_SOURCE_DIR}/Tests/CodegenTests/Counter.swift"
  -target arm64-apple-ios26.0 -sdk "${TOOLCHAIN_TEST_ROOT}/sdk"
  -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" -parse-as-library -module-name Fixture -O)
set(object "${TOOLCHAIN_TEST_ROOT}/Counter.o")
execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}" ${arguments}
  -module-cache-path "${TOOLCHAIN_TEST_ROOT}/simulator-cache" -o "${object}"
  RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error)
if(NOT status EQUAL 0 OR NOT EXISTS "${object}")
  message(FATAL_ERROR "The packaged compiler could not compile for arm64. ${status} ${output} ${error}")
endif()

execute_process(COMMAND xcrun lipo -archs "${object}" OUTPUT_VARIABLE architectures
  OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND xcrun otool -hv "${object}" OUTPUT_VARIABLE header COMMAND_ERROR_IS_FATAL ANY)
if(NOT architectures STREQUAL "arm64" OR NOT header MATCHES "ARM64 +ALL +0x00 +OBJECT")
  message(FATAL_ERROR "The compiler did not write an arm64 object. ${architectures} ${header}")
endif()
execute_process(COMMAND xcrun vtool -show-build "${object}" OUTPUT_VARIABLE build
  COMMAND_ERROR_IS_FATAL ANY)
if(NOT build MATCHES "platform IOS\n +minos 26\\.0\n")
  message(FATAL_ERROR "The object does not target iOS 26.0. ${build}")
endif()
execute_process(COMMAND xcrun nm -g -U -j "${object}" OUTPUT_VARIABLE symbols
  COMMAND_ERROR_IS_FATAL ANY)
string(REPLACE "\n" ";" symbols "${symbols}")
foreach(symbol "_$s7Fixture7CounterV5valueACSi_tcfC" "_$s7Fixture7CounterV9increment2byySi_tF"
    "_$s7Fixture5totalySiSaySiGF" "_$s7Fixture7CounterVMn")
  if(NOT symbol IN_LIST symbols)
    message(FATAL_ERROR "The object does not define ${symbol}.")
  endif()
endforeach()

set(reference "${TOOLCHAIN_TEST_ROOT}/Reference.o")
execute_process(COMMAND "${TOOLCHAIN_BOOTSTRAP_ROOT}/bin/swift-frontend" -frontend ${arguments}
  -module-cache-path "${TOOLCHAIN_TEST_ROOT}/reference-cache" -o "${reference}"
  COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND xcrun otool -t -X "${object}" OUTPUT_VARIABLE code COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND xcrun otool -t -X "${reference}" OUTPUT_VARIABLE expected_code
  COMMAND_ERROR_IS_FATAL ANY)
if(code STREQUAL "" OR NOT code STREQUAL expected_code)
  message(FATAL_ERROR "The packaged compiler's arm64 code differs from the bootstrap release.")
endif()
message(STATUS "The packaged compiler wrote an arm64 iOS object with the release's code.")
