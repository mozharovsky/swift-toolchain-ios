# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler builds a
# program that casts objects between types of the same generic Objective-C class. The program counts
# the calls of the Swift runtime. An unpatched compiler removes these casts, and nothing can check
# them then.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the generic cast check.")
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
set(sources "${TOOLCHAIN_SOURCE_DIR}/Tests/ObjectiveCTests")
execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target ${target} -fobjc-arc
  -Wall -Wextra -Werror -c "${sources}/GenericCasts.m" -o "${TOOLCHAIN_TEST_ROOT}/Runtime.o"
  COMMAND_ERROR_IS_FATAL ANY)
# Without optimization, the program calls the standard library for a cast of an array. The library
# makes its own calls of the runtime, which the program does not see.
set(removed_Onone "array forceArray")
set(removed_O "sameObject sameGeneric exactSuperclass")
set(removed_Osize "${removed_O}")
foreach(optimization Onone O Osize)
  set(program "${TOOLCHAIN_TEST_ROOT}/GenericCasts-${optimization}")
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
    -c "${sources}/GenericCasts.swift" -${optimization}
    -import-objc-header "${sources}/GenericCasts.h"
    -target ${target} -sdk "${sdk}" -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift"
    -parse-as-library -swift-version 6 -module-name Fixture
    -module-cache-path "${TOOLCHAIN_TEST_ROOT}/ModuleCache" -o "${program}.o"
    RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
  if(NOT status EQUAL 0 OR NOT EXISTS "${program}.o")
    message(FATAL_ERROR "The packaged compiler could not compile the casts with -${optimization}. \
${status} ${diagnostics}")
  endif()
  execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target ${target}
    "${program}.o" "${TOOLCHAIN_TEST_ROOT}/Runtime.o" "-L${sdk}/usr/lib/swift"
    "-L${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift/iphonesimulator"
    -Wl,-rpath,/usr/lib/swift -o "${program}" COMMAND_ERROR_IS_FATAL ANY)
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${program}"
    RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error
    OUTPUT_STRIP_TRAILING_WHITESPACE)
  if(NOT status EQUAL 0 OR NOT output STREQUAL removed_${optimization})
    message(FATAL_ERROR "With -${optimization}, the casts without a call of the runtime are \
'${output}' instead of '${removed_${optimization}}'. ${status} ${error}")
  endif()
endforeach()
message(STATUS "Casts between types of a generic Objective-C class call the runtime.")
