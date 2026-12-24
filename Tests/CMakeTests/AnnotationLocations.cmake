# The check annotates a file with the packaged simulator compiler in a booted iOS Simulator. The
# file has three properties with a macro that copies them. The compiler reports a warning in each
# property and in each copy. The annotation must place all six in the file and name the code that
# the macro copied.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the annotation location check.")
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
# The empty directory stands in for an Apple SDK, so the type check reads no SDK file.
file(MAKE_DIRECTORY "${TOOLCHAIN_TEST_ROOT}/sdk")
# The compiler loads macros only from the frameworks folder of the main bundle. The bundle of a tool
# is its directory.
file(COPY "${TOOLCHAIN_TEST_FRAMEWORKS}/" DESTINATION "${TOOLCHAIN_TEST_ROOT}/Frameworks"
  PATTERN SwiftCompilerSDK.framework EXCLUDE)
set(tool "${TOOLCHAIN_TEST_ROOT}/AnnotationTool")
execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target "${TOOLCHAIN_COMPILER_HOST}"
  -std=c17 -Wall -Wextra -Werror -Wpedantic -I "${TOOLCHAIN_SOURCE_DIR}/Sources/CompilerBridge"
  "${TOOLCHAIN_SOURCE_DIR}/Tests/CompilerBridgeTests/AnnotationTool.c"
  -F "${TOOLCHAIN_TEST_ROOT}/Frameworks" -framework SwiftCompilerBridge
  "-Wl,-rpath,@executable_path/Frameworks" -o "${tool}" COMMAND_ERROR_IS_FATAL ANY)

# The directive in the fixture must name the file by the path that the compiler reads.
set(fixture "${TOOLCHAIN_TEST_ROOT}/Expansions.swift")
file(READ "${TOOLCHAIN_SOURCE_DIR}/Tests/AnnotationTests/Expansions.swift" source)
string(REPLACE "file: \"Expansions.swift\"" "file: \"${fixture}\"" source "${source}")
file(WRITE "${fixture}" "${source}")
set(frameworks "${TOOLCHAIN_TEST_ROOT}/Frameworks")
execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}" "${fixture}"
  -typecheck "${fixture}" -target arm64-apple-ios26.0 -sdk "${TOOLCHAIN_TEST_ROOT}/sdk"
  -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" -parse-as-library -module-name Fixture
  -module-cache-path "${TOOLCHAIN_TEST_ROOT}/ModuleCache"
  -in-process-plugin-server-path
  "${frameworks}/SwiftInProcPluginServer.framework/SwiftInProcPluginServer"
  -load-resolved-plugin
  "${frameworks}/ObservationMacros.framework/ObservationMacros##ObservationMacros"
  RESULT_VARIABLE status OUTPUT_VARIABLE document ERROR_VARIABLE error)
if(NOT status EQUAL 0)
  message(FATAL_ERROR "The packaged compiler could not annotate the file. ${document} ${error}")
endif()

# Finds the UTF-8 offset of the text that follows a marker in the fixture.
function(offset_after output marker text)
  string(FIND "${source}" "${marker}" start)
  string(SUBSTRING "${source}" ${start} -1 rest)
  string(FIND "${rest}" "${text}" distance)
  math(EXPR offset "${start} + ${distance}")
  set(${output} ${offset} PARENT_SCOPE)
endfunction()
offset_after(property "var count" "old()")
offset_after(macro "of its own." "@ObservationTracked")
offset_after(closure "line: 15" "old()")
# The directive names the line of the brace. The column of the copy is past its end.
offset_after(line "    1\n" "}")
math(EXPR line "${line} + 1")
# The macro indents the copied observer, so the column of its warning is past the end of the line.
offset_after(observer "var observed" "old()")
offset_after(observer_line "var observed" "()\n")
math(EXPR observer_line "${observer_line} + 2")

# The macro copies the first property with its attribute.
string(FIND "${source}" "    /// The copy names the closing brace" end)
string(SUBSTRING "${source}" ${macro} -1 code)
math(EXPR length "${end} - ${macro}")
string(SUBSTRING "${code}" 0 ${length} code)
string(STRIP "${code}" code)
string(LENGTH "${code}" length)

set(expected "offset ${property}" "macroOffset ${macro} macroCode ${macro}+${length}"
  "offset ${closure}" "offset ${line}" "offset ${observer}" "offset ${observer_line}")
set(actual "")
string(JSON count LENGTH "${document}" diagnostics)
if(count GREATER 0)
  math(EXPR last "${count} - 1")
  foreach(index RANGE ${last})
    string(JSON message GET "${document}" diagnostics ${index} message)
    if(NOT message STREQUAL "'old()' is deprecated")
      message(FATAL_ERROR "The annotation has another diagnostic. ${message}")
    endif()
    # Each diagnostic adds one entry, so a warning without a place or with two places fails.
    set(place "")
    foreach(key offset macroOffset)
      string(JSON value ERROR_VARIABLE absent GET "${document}" diagnostics ${index} ${key})
      if(NOT absent)
        string(APPEND place "${key} ${value} ")
      endif()
    endforeach()
    string(JSON start ERROR_VARIABLE absent GET "${document}" diagnostics ${index} macroCode offset)
    if(NOT absent)
      string(JSON length GET "${document}" diagnostics ${index} macroCode length)
      string(APPEND place "macroCode ${start}+${length}")
    endif()
    string(STRIP "${place}" place)
    if(place STREQUAL "")
      set(place "no place")
    endif()
    list(APPEND actual "${place}")
  endforeach()
endif()
list(SORT expected)
list(SORT actual)
if(NOT actual STREQUAL expected)
  message(FATAL_ERROR "The annotation places the warnings at ${actual} instead of ${expected}.")
endif()
message(STATUS "The annotation places the warnings of macro expansions in the file.")
