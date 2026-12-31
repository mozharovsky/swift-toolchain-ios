# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler builds
# Tests/DiagnosticTests/ConstantRanges.swift. It must report the marked warnings at their lines and
# columns, and nothing else. A macro in the file copies an initial value with such a range. The
# compiler warns about the copy too, and the check ignores that warning.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the check of constant ranges.")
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
# The compiler loads macros only from the frameworks folder of the main bundle. The bundle of a tool
# is its directory.
set(frameworks "${TOOLCHAIN_TEST_ROOT}/Frameworks")
file(COPY "${TOOLCHAIN_TEST_FRAMEWORKS}/" DESTINATION "${frameworks}")
set(tool "${TOOLCHAIN_TEST_ROOT}/FrontendTool")
execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target "${TOOLCHAIN_COMPILER_HOST}"
  -Wall -Wextra -Werror -Wpedantic -I "${TOOLCHAIN_SOURCE_DIR}/Sources/CompilerBridge"
  "${TOOLCHAIN_SOURCE_DIR}/Tests/CompilerBridgeTests/FrontendTool.c"
  -F "${frameworks}" -framework SwiftCompilerBridge
  "-Wl,-rpath,@executable_path/Frameworks" -o "${tool}" COMMAND_ERROR_IS_FATAL ANY)

set(fixture "${TOOLCHAIN_SOURCE_DIR}/Tests/DiagnosticTests/ConstantRanges.swift")
set(warning_bound "argument must be an integer literal")
set(warning_range "not an integer range")
file(READ "${fixture}" source)
# A list in CMake drops empty elements unless each line has a character.
string(REPLACE ";" "," source "${source}")
string(REPLACE "[" "(" source "${source}")
string(REPLACE "]" ")" source "${source}")
string(REPLACE "\n" " ;" lines "${source}")
# Each warning is expected twice. The frontend prints it, and the tool prints the copy that the bridge
# captured.
set(expected "")
set(number 0)
set(code 0)
foreach(line IN LISTS lines)
  math(EXPR number "${number} + 1")
  if(line MATCHES "^ *// *\\^ (bound|range) $")
    set(text "${warning_${CMAKE_MATCH_1}}")
    string(FIND "${line}" "^" column)
    math(EXPR column "${column} + 1")
    set(warning "${code}:${column}: warning: non-constant range: ${text}")
    list(APPEND expected "${warning}" "${warning}")
  else()
    set(code "${number}")
  endif()
endforeach()
list(LENGTH expected count)
if(count EQUAL 0)
  message(FATAL_ERROR "The fixture has no marks.")
endif()
list(SORT expected COMPARE NATURAL)

set(options -target arm64-apple-ios26.0 -sdk "${TOOLCHAIN_TEST_ROOT}/sdk"
  -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" -parse-as-library -swift-version 6
  -module-cache-path "${TOOLCHAIN_TEST_ROOT}/module-cache" -diagnostic-style llvm)
execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
  -emit-module "${TOOLCHAIN_SOURCE_DIR}/Tests/DiagnosticTests/ConstantRangesModule.swift"
  -module-name Loops ${options} -o "${TOOLCHAIN_TEST_ROOT}/Loops.swiftmodule"
  COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
  -c "${fixture}" -module-name Fixture ${options} -I "${TOOLCHAIN_TEST_ROOT}"
  -in-process-plugin-server-path
  "${frameworks}/SwiftInProcPluginServer.framework/SwiftInProcPluginServer"
  -load-resolved-plugin
  "${frameworks}/ObservationMacros.framework/ObservationMacros##ObservationMacros"
  -o "${TOOLCHAIN_TEST_ROOT}/Fixture.o"
  RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
string(REPLACE ";" "," lines "${diagnostics}")
string(REGEX MATCHALL "[^\n]*: (warning|error): [^\n]*" reported "${lines}")
list(FILTER reported EXCLUDE REGEX "@__swiftmacro_[^/]*\\.swift:[0-9:]+ warning: non-constant range: ")
# A diagnostic in another file keeps its whole line and so differs from every expected one.
list(TRANSFORM reported REPLACE "^.*/ConstantRanges\\.swift:([0-9]+:[0-9]+: .*[^ ]) *$" "\\1")
list(SORT reported COMPARE NATURAL)
if(NOT status EQUAL 0 OR NOT reported STREQUAL expected)
  set(missing ${expected})
  list(REMOVE_ITEM missing ${reported})
  set(additional ${reported})
  list(REMOVE_ITEM additional ${expected})
  message(FATAL_ERROR "The compiler ended with ${status}. It did not report \"${missing}\", and it \
reported \"${additional}\". ${diagnostics}")
endif()
math(EXPR count "${count} / 2")
message(STATUS "The compiler warns about ${count} ranges that can change.")
