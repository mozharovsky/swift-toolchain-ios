# The check compiles the patched Observation macros with the bootstrap release for this machine. The
# compiler must report errors in property observers at the path of their file, even if a file in
# another folder has the same name. It must also place the code of the observers at its own lines, in
# errors and in the debug information. Errors must have the column of the code too.
if(NOT IS_DIRECTORY "${TOOLCHAIN_SWIFT_SOURCE}" OR NOT DEFINED TOOLCHAIN_TEST_ROOT)
  message(FATAL_ERROR "Set TOOLCHAIN_SWIFT_SOURCE to the pinned Swift source.")
endif()
if(NOT EXISTS "${TOOLCHAIN_BOOTSTRAP_ROOT}/bin/swiftc")
  message(FATAL_ERROR "Set TOOLCHAIN_BOOTSTRAP_ROOT to the pinned Swift toolchain usr directory.")
endif()
include("${TOOLCHAIN_SOURCE_DIR}/CMake/ObservationMacros.cmake")
file(REMOVE_RECURSE "${TOOLCHAIN_TEST_ROOT}")
toolchain_copy_observation_macros("${TOOLCHAIN_TEST_ROOT}" sources)

execute_process(COMMAND xcrun --sdk macosx --show-sdk-path
  OUTPUT_VARIABLE sdk OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
set(host "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift/host")
set(plugins "${TOOLCHAIN_TEST_ROOT}/plugins")
file(MAKE_DIRECTORY "${plugins}")
# The SwiftSyntax modules of the release are resilient. Swift 6 mode rejects the switches of the
# macros over their enumerations.
execute_process(COMMAND "${CMAKE_COMMAND}" -E env "SDKROOT=${sdk}"
  "${TOOLCHAIN_BOOTSTRAP_ROOT}/bin/swiftc" -sdk "${sdk}" -emit-library -parse-as-library
  -swift-version 5 -module-name ObservationMacros
  -module-cache-path "${TOOLCHAIN_TEST_ROOT}/ModuleCache"
  -I "${host}" -L "${host}" -Xlinker -rpath -Xlinker "${host}"
  -o "${plugins}/libObservationMacros.dylib" ${sources} COMMAND_ERROR_IS_FATAL ANY)

# The last folder needs a raw string literal, which the directive does not accept. The macro then
# names the file as the unpatched macro does.
set(files "Views/Model.swift" "Models/Model.swift" "\"Quoted\"/Model.swift")
foreach(file IN LISTS files)
  configure_file("${TOOLCHAIN_SOURCE_DIR}/Tests/ObservationMacroTests/Model.swift"
    "${TOOLCHAIN_TEST_ROOT}/${file}" COPYONLY)
endforeach()
cmake_host_system_information(RESULT architecture QUERY OS_PLATFORM)
set(frontend "${TOOLCHAIN_BOOTSTRAP_ROOT}/bin/swiftc" -frontend -module-name Fixture
  -parse-as-library -target "${architecture}-apple-macosx14.0" -sdk "${sdk}"
  -plugin-path "${plugins}" -module-cache-path "${TOOLCHAIN_TEST_ROOT}/ModuleCache"
  -diagnostic-style=llvm)
execute_process(COMMAND ${frontend} -typecheck ${files}
  WORKING_DIRECTORY "${TOOLCHAIN_TEST_ROOT}" OUTPUT_VARIABLE output ERROR_VARIABLE output)

set(expected "")
foreach(name "Views/Model.swift" "Models/Model.swift" "Fixture/Model.swift")
  list(APPEND expected "${name}:9" "${name}:12")
endforeach()
string(REGEX MATCHALL "[^\n]*:[0-9]+:[0-9]+: error:" errors "${output}")
set(actual "")
foreach(error IN LISTS errors)
  string(REGEX REPLACE ":[0-9]+: error:$" "" place "${error}")
  list(APPEND actual "${place}")
endforeach()
list(SORT expected)
list(SORT actual)
if(NOT actual STREQUAL expected)
  message(FATAL_ERROR "The errors are at ${actual} instead of ${expected}. ${output}")
endif()
message(STATUS "The errors in property observers name the path of their file.")

# The observers in Layouts.swift have different layouts before a call at a marked line.
set(layouts "${TOOLCHAIN_SOURCE_DIR}/Tests/ObservationMacroTests/Layouts.swift")
file(READ "${layouts}" source)
string(REPLACE ";" "," source "${source}")
# A list in CMake drops empty elements unless each line has a character.
string(REPLACE "\n" " ;" source "${source}")
set(expected "")
set(expected_errors "")
set(number 0)
foreach(line IN LISTS source)
  math(EXPR number "${number} + 1")
  if(line MATCHES "// marked $")
    list(APPEND expected ${number})
    # The error is at the argument.
    string(FIND "${line}" "mark(" column)
    math(EXPR column "${column} + 6")
    list(APPEND expected_errors "${number}:${column}")
  endif()
endforeach()
list(LENGTH expected count)
if(NOT count EQUAL 26)
  message(FATAL_ERROR "Layouts.swift has ${count} marked lines instead of 26.")
endif()

# With this condition, each marked call is an error.
execute_process(COMMAND ${frontend} -typecheck -D ERRORS "${layouts}"
  OUTPUT_VARIABLE output ERROR_VARIABLE output)
string(REGEX MATCHALL "Layouts\\.swift:[0-9]+:[0-9]+: error:" errors "${output}")
set(actual "")
foreach(error IN LISTS errors)
  string(REGEX REPLACE "^.*:([0-9]+:[0-9]+): error:$" "\\1" place "${error}")
  list(APPEND actual "${place}")
endforeach()
list(SORT actual COMPARE NATURAL)
if(NOT actual STREQUAL expected_errors)
  message(FATAL_ERROR "The errors in Layouts.swift are at ${actual} instead of \
${expected_errors}. ${output}")
endif()

# A failure of a program takes its line from the debug information of the call.
execute_process(COMMAND ${frontend} -emit-ir -Onone -gline-tables-only "${layouts}"
  OUTPUT_VARIABLE output COMMAND_ERROR_IS_FATAL ANY)
string(REGEX MATCHALL "call swiftcc void @\"[^\"]*4mark[^\"]*\"\\([^\n]*, !dbg ![0-9]+" calls "${output}")
set(actual "")
foreach(call IN LISTS calls)
  string(REGEX REPLACE "^.*, !dbg (![0-9]+)$" "\\1" location "${call}")
  if(NOT output MATCHES "\n${location} = !DILocation\\(line: ([0-9]+),")
    message(FATAL_ERROR "The debug information has no line for a call. ${call}")
  endif()
  list(APPEND actual ${CMAKE_MATCH_1})
endforeach()
list(SORT actual COMPARE NATURAL)
if(NOT actual STREQUAL expected)
  message(FATAL_ERROR "The debug information has the calls in Layouts.swift at the lines \
${actual} instead of ${expected}.")
endif()
message(STATUS "The code in property observers keeps its lines.")
