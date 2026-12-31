# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler builds
# Tests/DiagnosticTests/DeprecatedUses.swift once for each condition in the file, with and without
# -always-warn-deprecated-prefix. With the option, it must report one warning at each marked line. All
# other diagnostics must be the same in both builds, with one exception. If a declaration has two
# deprecations, only the build without the option can report the other message. In code that can never
# run, the option must change nothing.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the check of deprecated uses.")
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

set(fixture "${TOOLCHAIN_SOURCE_DIR}/Tests/DiagnosticTests/DeprecatedUses")
set(prefix "closed: ")
file(READ "${fixture}.swift" source)
# A list in CMake drops empty elements unless each line has a character.
string(REPLACE ";" "," source "${source}")
string(REPLACE "[" "(" source "${source}")
string(REPLACE "]" ")" source "${source}")
string(REPLACE "\n" " ;" lines "${source}")
# Each warning is expected twice. The frontend prints it, and the tool prints the copy that the bridge
# captured.
set(expected "")
set(expected_soft "")
set(never_runs "")
set(number 0)
foreach(line IN LISTS lines)
  math(EXPR number "${number} + 1")
  if(line MATCHES "[^ ] // (${prefix}.*[^ ]) $")
    set(warning "${number}: warning: ${CMAKE_MATCH_1}")
    list(APPEND expected_soft "${warning}" "${warning}")
    # The deployment target is earlier than the version of this deprecation.
    if(NOT warning MATCHES ": ${prefix}later$")
      list(APPEND expected "${warning}" "${warning}")
    endif()
  elseif(line MATCHES "[^ ] // never runs $")
    list(APPEND never_runs "${number}")
  endif()
endforeach()
list(LENGTH expected_soft count)
if(count EQUAL 0 OR never_runs STREQUAL "")
  message(FATAL_ERROR "The fixture has no marks.")
endif()
list(JOIN never_runs "|" never_runs)

# Sets NAME_closed to the diagnostics whose message starts with the prefix and NAME_others to the rest.
function(compile name condition)
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
    -c "${fixture}.swift" -import-objc-header "${fixture}.h" -D "${condition}" ${ARGN}
    -target arm64-apple-ios26.0 -sdk "${TOOLCHAIN_TEST_ROOT}/sdk"
    -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" -parse-as-library -swift-version 6
    -module-name Fixture -module-cache-path "${TOOLCHAIN_TEST_ROOT}/module-cache"
    -diagnostic-style llvm -o "${TOOLCHAIN_TEST_ROOT}/Fixture.o"
    RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
  # Only the ordinary deprecations of this condition are errors.
  set(expected_status 0)
  if(condition STREQUAL "ERROR")
    set(expected_status 1)
  endif()
  if(NOT status STREQUAL expected_status)
    message(FATAL_ERROR "With ${condition}, the compiler ended with ${status}. ${diagnostics}")
  endif()
  string(REPLACE ";" "," lines "${diagnostics}")
  string(REGEX MATCHALL "[^\n]*: (warning|error): [^\n]*" closed "${lines}")
  set(others "${closed}")
  list(FILTER closed INCLUDE REGEX ": ${prefix}")
  list(FILTER closed EXCLUDE REGEX ": old: ")
  list(REMOVE_ITEM others ${closed})
  list(TRANSFORM closed REPLACE " \\[#[A-Za-z]+\\] *$" "")
  list(TRANSFORM closed REPLACE
    "^.*/DeprecatedUses\\.swift:([0-9]+):[0-9]+: (warning|error): .*: (${prefix}.*)$" "\\1: \\2: \\3")
  list(SORT closed COMPARE NATURAL)
  set(${name}_closed "${closed}" PARENT_SCOPE)
  set(${name}_others "${others}" PARENT_SCOPE)
endfunction()

foreach(condition PLAIN DEPRECATED UNAVAILABLE OBSOLETED IGNORED WARNING ERROR SOFT)
  set(options "")
  if(condition STREQUAL "SOFT")
    set(options -warn-soft-deprecated)
    set(expected "${expected_soft}")
  endif()
  compile(without "${condition}" ${options})
  compile(with "${condition}" ${options} -always-warn-deprecated-prefix "${prefix}")
  set(expected_here "${without_closed}")
  if(NOT condition MATCHES "^(UNAVAILABLE|OBSOLETED)$")
    # The ordinary rules of Swift report some of the uses in code that can never run.
    list(FILTER expected_here INCLUDE REGEX "^(${never_runs}): ")
    list(APPEND expected_here ${expected})
    list(SORT expected_here COMPARE NATURAL)
    # The option replaces the other message of a declaration with two deprecations. In code that can
    # never run, both builds report it.
    set(kept "")
    foreach(diagnostic IN LISTS without_others)
      if(diagnostic MATCHES "\\.swift:(${never_runs}):" OR NOT diagnostic MATCHES ": other: ")
        list(APPEND kept "${diagnostic}")
      endif()
    endforeach()
    set(without_others "${kept}")
  endif()
  if(NOT with_closed STREQUAL expected_here)
    message(FATAL_ERROR "With ${condition}, the compiler reported \"${with_closed}\" instead of \
\"${expected_here}\".")
  endif()
  if(NOT with_others STREQUAL without_others)
    message(FATAL_ERROR "With ${condition}, the option changed other diagnostics from \
\"${without_others}\" to \"${with_others}\".")
  endif()
endforeach()
math(EXPR count "${count} / 2")
message(STATUS "The compiler warns at ${count} uses, one of them only with -warn-soft-deprecated.")
