# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler builds calls
# with and without stack arguments for arm64 iOS, and the object file must have the sizes that the
# comments of the source name. An unpatched compiler rejects the option. A compiler that merges two
# calls with different stack arguments gives one size for both.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the stack argument check.")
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

set(source "${TOOLCHAIN_SOURCE_DIR}/Tests/CodegenTests/StackArguments.swift")
set(object "${TOOLCHAIN_TEST_ROOT}/StackArguments.o")
execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
  -c "${source}" -O -import-objc-header "${TOOLCHAIN_SOURCE_DIR}/Tests/CodegenTests/StackArguments.h"
  -Xllvm -aarch64-emit-stack-argument-sizes
  -target arm64-apple-ios26.0 -sdk "${TOOLCHAIN_TEST_ROOT}/sdk"
  -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" -parse-as-library -module-name Fixture
  -module-cache-path "${TOOLCHAIN_TEST_ROOT}/module-cache" -o "${object}"
  RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error)
if(NOT status EQUAL 0 OR NOT EXISTS "${object}")
  message(FATAL_ERROR "The packaged compiler could not compile the calls. ${status} ${output} ${error}")
endif()
# Sets a variable to the contents of a section as a list of numbers with 4 bytes.
function(read_section segment name output)
  execute_process(COMMAND xcrun otool -X -s ${segment} ${name} "${object}" OUTPUT_VARIABLE dump
    COMMAND_ERROR_IS_FATAL ANY)
  # Each line starts with an address.
  string(REGEX REPLACE "\n[0-9a-f]+[ \t]" " " dump "\n${dump}")
  string(REGEX MATCHALL "[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]" words
    "${dump}")
  set(${output} "${words}" PARENT_SCOPE)
endfunction()
read_section(__TEXT __text code)
read_section(__LLVM __stack_args section)
execute_process(COMMAND xcrun nm -s __TEXT __text "${object}" OUTPUT_VARIABLE symbols
  COMMAND_ERROR_IS_FATAL ANY)

list(LENGTH section length)
if(length LESS 2)
  message(FATAL_ERROR "The object file has no section for the sizes of stack arguments.")
endif()
list(POP_FRONT section version zero)
if(NOT version STREQUAL "00000001" OR NOT zero STREQUAL "00000000")
  message(FATAL_ERROR "The section starts with ${version} ${zero} instead of its version.")
endif()

# The sizes of each function are in a variable with the address of the function in its name.
set(functions "")
while(section)
  list(POP_FRONT section address high size count)
  if(NOT high STREQUAL "00000000")
    message(FATAL_ERROR "A record has the address ${high}${address}, which is not in the file.")
  endif()
  list(APPEND functions ${address})
  set(sizes_${address} "")
  math(EXPR size "0x${size}")
  math(EXPR count "0x${count}")
  while(count GREATER 0)
    list(POP_FRONT section offset bytes)
    math(EXPR count "${count} - 1")
    math(EXPR offset "0x${offset}")
    math(EXPR index "(0x${address} + ${offset}) / 4")
    list(GET code ${index} instruction)
    # The instructions are `bl` and `b` to a symbol, and `blr` and `br` to a register.
    math(EXPR direct "(0x${instruction} >> 26) & 0x1f")
    math(EXPR indirect "(0x${instruction} >> 10) & 0x3ff7ff")
    if(NOT offset LESS size OR NOT (direct EQUAL 5 OR indirect EQUAL 0x3587c0))
      message(FATAL_ERROR "The entry at ${offset} of ${address} names the instruction ${instruction}.")
    endif()
    if(bytes STREQUAL "ffffffff")
      list(APPEND sizes_${address} unknown)
    else()
      math(EXPR bytes "0x${bytes}")
      list(APPEND sizes_${address} ${bytes})
    endif()
  endwhile()
endwhile()

file(READ "${source}" text)
string(REGEX MATCHALL "// sizes of [a-zA-Z]+: [^\n]*" marks "${text}")
string(REGEX MATCHALL ": no record" missing "${marks}")
string(REGEX MATCHALL "[0-9a-f]+ [tT] _[^\n]*" symbols "${symbols}")
list(LENGTH missing missing_count)
list(LENGTH symbols symbol_count)
list(LENGTH functions function_count)
math(EXPR expected_count "${symbol_count} - ${missing_count}")
if(NOT function_count EQUAL expected_count)
  message(FATAL_ERROR "The section has ${function_count} records instead of ${expected_count}.")
endif()

foreach(mark IN LISTS marks)
  string(REGEX REPLACE "^// sizes of ([a-zA-Z]+): (.*)$" "\\1;\\2" mark "${mark}")
  list(POP_FRONT mark name expected)
  if(NOT ";${symbols};" MATCHES ";0*([0-9a-f]+) [tT] _${name};")
    message(FATAL_ERROR "The object file has no function ${name}.")
  endif()
  string(LENGTH "${CMAKE_MATCH_1}" digits)
  math(EXPR padding "8 - ${digits}")
  string(REPEAT "0" ${padding} zeros)
  set(address "${zeros}${CMAKE_MATCH_1}")
  string(REPLACE ";" " " sizes "${sizes_${address}}")
  if(NOT address IN_LIST functions)
    set(sizes "no record")
  elseif(sizes STREQUAL "")
    set(sizes none)
  endif()
  if(NOT sizes STREQUAL expected)
    message(FATAL_ERROR "The calls of ${name} have the sizes ${sizes} instead of ${expected}.")
  endif()
endforeach()
message(STATUS "The object file has the size of the stack arguments of each call.")
