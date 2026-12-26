# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler builds a
# program with calls that take a value by address and release the last other reference to it. An
# unpatched compiler lets the value end during the call if it optimizes the program.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the indirect argument check.")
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
file(MAKE_DIRECTORY "${TOOLCHAIN_TEST_ROOT}")
set(tool "${TOOLCHAIN_TEST_ROOT}/FrontendTool")
execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target "${TOOLCHAIN_COMPILER_HOST}"
  -Wall -Wextra -Werror -Wpedantic -I "${TOOLCHAIN_SOURCE_DIR}/Sources/CompilerBridge"
  "${TOOLCHAIN_SOURCE_DIR}/Tests/CompilerBridgeTests/FrontendTool.c"
  -F "${TOOLCHAIN_TEST_FRAMEWORKS}" -framework SwiftCompilerBridge
  "-Wl,-rpath,${TOOLCHAIN_TEST_FRAMEWORKS}" -o "${tool}" COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" --show-sdk-path
  OUTPUT_VARIABLE sdk OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)

set(target arm64-apple-ios26.0-simulator)
# Two instances exist during the first call, and one exists after it.
set(expected "2 1\nA STRING ON THE HEAPA STRING ON THE HEAP\n")
foreach(optimization Onone O Osize)
  set(program "${TOOLCHAIN_TEST_ROOT}/IndirectArguments-${optimization}")
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
    -c "${TOOLCHAIN_SOURCE_DIR}/Tests/CodegenTests/IndirectArguments.swift" -${optimization}
    -target ${target} -sdk "${sdk}" -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift"
    -swift-version 6 -module-name Tests
    -module-cache-path "${TOOLCHAIN_TEST_ROOT}/ModuleCache" -o "${program}.o"
    RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
  if(NOT status EQUAL 0 OR NOT EXISTS "${program}.o")
    message(FATAL_ERROR "The packaged compiler could not compile the program with indirect \
arguments with -${optimization}. ${status} ${diagnostics}")
  endif()
  execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target ${target}
    "${program}.o" "-L${sdk}/usr/lib/swift"
    "-L${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift/iphonesimulator"
    -Wl,-rpath,/usr/lib/swift -o "${program}" COMMAND_ERROR_IS_FATAL ANY)
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${program}"
    RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error)
  if(NOT status EQUAL 0 OR NOT output STREQUAL expected)
    message(FATAL_ERROR "The program with indirect arguments gave the wrong output after a build \
with -${optimization}. ${status} ${output} ${error}")
  endif()
endforeach()
message(STATUS "Arguments that a call takes by address stay alive until the call returns.")
