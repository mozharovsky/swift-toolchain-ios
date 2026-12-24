# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler builds two
# inlined calls for arm64 iOS with optimization. The first call follows a #sourceLocation directive,
# and the debug information must name the file and the line of the directive. An unpatched compiler
# names the file of the function instead. The second call is in a thunk. A thunk has no file, so the
# debug information must not name one.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the inlined call check.")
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
file(MAKE_DIRECTORY "${TOOLCHAIN_TEST_ROOT}/sdk")
set(tool "${TOOLCHAIN_TEST_ROOT}/FrontendTool")
execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target "${TOOLCHAIN_COMPILER_HOST}"
  -Wall -Wextra -Werror -Wpedantic -I "${TOOLCHAIN_SOURCE_DIR}/Sources/CompilerBridge"
  "${TOOLCHAIN_SOURCE_DIR}/Tests/CompilerBridgeTests/FrontendTool.c"
  -F "${TOOLCHAIN_TEST_FRAMEWORKS}" -framework SwiftCompilerBridge
  "-Wl,-rpath,${TOOLCHAIN_TEST_FRAMEWORKS}" -o "${tool}" COMMAND_ERROR_IS_FATAL ANY)

set(object "${TOOLCHAIN_TEST_ROOT}/InlinedCalls.o")
execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
  -c "${TOOLCHAIN_SOURCE_DIR}/Tests/CodegenTests/InlinedCalls.swift" -O -gline-tables-only
  -target arm64-apple-ios26.0 -sdk "${TOOLCHAIN_TEST_ROOT}/sdk"
  -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" -parse-as-library -module-name Fixture
  -module-cache-path "${TOOLCHAIN_TEST_ROOT}/module-cache" -o "${object}"
  RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error)
if(NOT status EQUAL 0 OR NOT EXISTS "${object}")
  message(FATAL_ERROR "The packaged compiler could not compile the calls. ${status} ${output} ${error}")
endif()

execute_process(COMMAND xcrun dwarfdump --debug-info "${object}" OUTPUT_VARIABLE entries
  COMMAND_ERROR_IS_FATAL ANY)
string(REGEX MATCHALL "DW_AT_call_file[^\n]*\n[ \t]*DW_AT_call_line[^\n]*" calls "${entries}")
set(places "")
foreach(call IN LISTS calls)
  string(REGEX REPLACE "^DW_AT_call_file[ \t]*\\(\"([^\"]*/)?([^\"/]*)\"\\)\n[ \t]*DW_AT_call_line[ \t]*\\(([0-9]+)\\)$"
    "\\2:\\3" place "${call}")
  list(APPEND places "${place}")
endforeach()
list(SORT places)
set(expected "<compiler-generated>:31" "Moved.swift:100")
if(NOT places STREQUAL expected)
  message(FATAL_ERROR "The inlined calls are at ${places} instead of ${expected}.")
endif()
message(STATUS "The debug information names the file of an inlined call.")
