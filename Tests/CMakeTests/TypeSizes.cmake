# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler builds
# Tests/DiagnosticTests/TypeSizes.swift once for each condition in the file. It must report the error
# that the comment of the branch names, and no other error. A branch without an error must compile.
# Other comments can name options for the branch and the source line that the error must quote.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the type size check.")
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

set(fixture "${TOOLCHAIN_SOURCE_DIR}/Tests/DiagnosticTests/TypeSizes.swift")
file(STRINGS "${fixture}" lines REGEX "^ *(#if|#elseif|// error:|// options:|// line:) ")
set(conditions "")
foreach(line IN LISTS lines)
  if(line MATCHES "^#[a-z]+ ([A-Z]+)$")
    set(condition "${CMAKE_MATCH_1}")
    list(APPEND conditions "${condition}")
    set(expected_${condition} "")
    set(options_${condition} "")
    set(line_${condition} "")
  elseif(line MATCHES "^ *// options: (.*)$")
    separate_arguments(options_${condition} UNIX_COMMAND "${CMAKE_MATCH_1}")
  elseif(line MATCHES "^ *// line: (.*)$")
    set(line_${condition} "${CMAKE_MATCH_1}")
  elseif(line MATCHES "^ *// (error: .*)$")
    set(expected_${condition} "${CMAKE_MATCH_1}")
  else()
    message(FATAL_ERROR "The check cannot read this line of the fixture. ${line}")
  endif()
endforeach()

foreach(condition IN LISTS conditions)
  set(expected "${expected_${condition}}")
  set(expected_status 1)
  if(expected STREQUAL "")
    set(expected_status 0)
  endif()
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
    -c "${fixture}" -D "${condition}" ${options_${condition}} -O
    -target arm64-apple-ios26.0 -sdk "${TOOLCHAIN_TEST_ROOT}/sdk"
    -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" -parse-as-library -swift-version 6
    -module-name Fixture -module-cache-path "${TOOLCHAIN_TEST_ROOT}/module-cache"
    -diagnostic-style llvm -o "${TOOLCHAIN_TEST_ROOT}/${condition}.o"
    RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
  # A semicolon divides a list in CMake. The fixture names only the type and the limit.
  string(REPLACE ";" "," lines "${diagnostics}")
  string(REGEX REPLACE " is too large to be represented, [^\n]* must be less than " " needs less than "
    lines "${lines}")
  string(REGEX MATCHALL "error: [^\n]*" errors "${lines}")
  # The frontend prints each error, and the tool prints the copy that the bridge captured.
  list(REMOVE_DUPLICATES errors)
  if(NOT status STREQUAL expected_status OR NOT errors STREQUAL expected)
    message(FATAL_ERROR "With ${condition}, the compiler ended with ${status} and reported \
\"${errors}\" instead of \"${expected}\". ${diagnostics}")
  endif()
  # The compiler quotes the source line below the error.
  string(REGEX REPLACE "\n +" "\n" quoted "${diagnostics}")
  string(REGEX MATCH "less than .*$" size "${expected}")
  string(FIND "${quoted}" "${size}\n${line_${condition}}" place)
  if(NOT line_${condition} STREQUAL "" AND place EQUAL -1)
    message(FATAL_ERROR "With ${condition}, the error does not quote \"${line_${condition}}\". \
${diagnostics}")
  endif()
endforeach()
list(LENGTH conditions count)
message(STATUS "The compiler checks the sizes of the types in ${count} builds.")
