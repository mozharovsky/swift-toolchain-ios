# The check completes in a file with the packaged simulator compiler in a booted iOS Simulator. It
# compares the rows of a type's members with Rows.txt, so the names keep their form and the
# descriptions keep the names of the parameters. It then completes a function of the standard
# library twice. The second process reads the row from the module cache on disk. Two more
# completions show a function as a call and as a reference. At last the check compares the kinds
# of the positions after an at sign.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the completion row check.")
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
file(MAKE_DIRECTORY "${TOOLCHAIN_TEST_ROOT}/sdk" "${TOOLCHAIN_TEST_ROOT}/CompletionCache")
set(tool "${TOOLCHAIN_TEST_ROOT}/CompletionTool")
execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target "${TOOLCHAIN_COMPILER_HOST}"
  -std=c17 -Wall -Wextra -Werror -Wpedantic -I "${TOOLCHAIN_SOURCE_DIR}/Sources/CompilerBridge"
  "${TOOLCHAIN_SOURCE_DIR}/Tests/CompilerBridgeTests/CompletionTool.c"
  -F "${TOOLCHAIN_TEST_FRAMEWORKS}" -framework SwiftCompilerBridge
  "-Wl,-rpath,${TOOLCHAIN_TEST_FRAMEWORKS}" -o "${tool}" COMMAND_ERROR_IS_FATAL ANY)
set(fixture "${TOOLCHAIN_SOURCE_DIR}/Tests/CompletionTests/Rows.swift")
file(READ "${fixture}" source)

# Completes after a marker. Returns one line for each item and, in the variable with the suffix _kind,
# the kind of the position.
function(completion_rows output marker)
  string(FIND "${source}" "${marker}" start)
  string(LENGTH "${marker}" length)
  math(EXPR offset "${start} + ${length}")
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}" "${fixture}"
    ${offset} "${TOOLCHAIN_TEST_ROOT}/CompletionCache"
    -typecheck "${fixture}" -target arm64-apple-ios26.0 -sdk "${TOOLCHAIN_TEST_ROOT}/sdk"
    -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" -parse-as-library -module-name Fixture
    -module-cache-path "${TOOLCHAIN_TEST_ROOT}/ModuleCache"
    RESULT_VARIABLE status OUTPUT_VARIABLE document ERROR_VARIABLE error)
  if(NOT status EQUAL 0)
    message(FATAL_ERROR "The packaged compiler could not complete the file. ${document} ${error}")
  endif()
  set(rows "")
  string(JSON count LENGTH "${document}" items)
  if(count GREATER 0)
    math(EXPR last "${count} - 1")
    foreach(index RANGE ${last})
      foreach(key name description sourceText)
        string(JSON ${key} GET "${document}" items ${index} ${key})
      endforeach()
      set(row "${name} | ${description} | ${sourceText} |")
      # Another value than true makes the row differ from the expected one.
      string(JSON unsafe ERROR_VARIABLE absent GET "${document}" items ${index} unsafe)
      if(NOT absent)
        string(REPLACE "ON" "unsafe" unsafe "${unsafe}")
        string(APPEND row " ${unsafe}")
      endif()
      list(APPEND rows "${row}")
    endforeach()
  endif()
  list(SORT rows)
  string(REPLACE ";" "\n" rows "${rows}")
  string(JSON kind GET "${document}" completionKind)
  set(${output} "${rows}\n" PARENT_SCOPE)
  set(${output}_kind "${kind}" PARENT_SCOPE)
endfunction()

file(READ "${TOOLCHAIN_SOURCE_DIR}/Tests/CompletionTests/Rows.txt" expected)
completion_rows(actual "    shelf.")
if(NOT actual STREQUAL expected)
  message(FATAL_ERROR "The completion lists\n${actual}instead of\n${expected}")
endif()

# Requires a row that starts with the text and ends with the safety, which is empty or "unsafe".
# Other names can contain the letters before the cursor, so the list has more rows.
function(expect_row rows start safety)
  string(FIND "\n${rows}" "\n${start} |" position)
  if(position EQUAL -1)
    message(FATAL_ERROR "The completion lists\n${rows}without\n${start}")
  endif()
  string(SUBSTRING "${rows}" ${position} -1 row)
  string(REGEX REPLACE "\n.*" "" row "${row}")
  string(REGEX REPLACE "^.*\\| ?" "" actual "${row}")
  if(NOT actual STREQUAL "${safety}")
    message(FATAL_ERROR "The row must end with \"${safety}\": ${row}")
  endif()
endfunction()

completion_rows(first "    unsafeBit")
file(GLOB written "${TOOLCHAIN_TEST_ROOT}/CompletionCache/*")
if(written STREQUAL "")
  message(FATAL_ERROR "The completion wrote no module cache.")
endif()
# A process that cannot read the cache writes it again, which changes the time of a file.
execute_process(COMMAND touch -t 202001010000 ${written} COMMAND_ERROR_IS_FATAL ANY)
completion_rows(second "    unsafeBit")
file(GLOB cache "${TOOLCHAIN_TEST_ROOT}/CompletionCache/*")
foreach(file IN LISTS cache)
  file(TIMESTAMP "${file}" year "%Y")
  if(NOT year EQUAL 2020)
    message(FATAL_ERROR "The second completion wrote ${file} instead of reading the cache.")
  endif()
endforeach()
# An extension of a protocol declares the initializer of the pointer, so only its type is unsafe.
foreach(rows IN ITEMS "${first}" "${second}")
  expect_row("${rows}" "unsafeBitCast(:to:) | unsafeBitCast(_ x: T, to type: U.Type)" unsafe)
  expect_row("${rows}" "UnsafeRawPointer(bitPattern:) | UnsafeRawPointer(bitPattern: Int)" unsafe)
endforeach()

completion_rows(calls "    resto")
expect_row("${calls}" "restock(:) | restock(_ count: Int)" "")
expect_row("${calls}" "restock(:from:) | restock(_ count: Int, from source: UnsafeRawPointer?)" unsafe)
completion_rows(references "-> Void = resto")
expect_row("${references}" "restock(_:from:) | restock(_:from:)" unsafe)

completion_rows(parameter "func run(_ action: @")
completion_rows(inherited "struct Crate: @")
completion_rows(accessor "        Int")
if(NOT "${parameter_kind} ${inherited_kind} ${accessor_kind}" STREQUAL "attribute attribute other")
  message(FATAL_ERROR "The positions have the kinds ${parameter_kind}, ${inherited_kind}, and \
${accessor_kind} instead of attribute, attribute, and other.")
endif()
message(STATUS "The completion rows name their parameters and their safety.")
