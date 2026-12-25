# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler builds a
# program whose asynchronous methods run on the actor of their caller and can be called from
# Objective-C. An unpatched compiler crashes on them. The program checks the values and the actor
# that each method receives from Swift and from Objective-C.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the asynchronous method check.")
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
foreach(optimization O Onone)
  set(program "${TOOLCHAIN_TEST_ROOT}/AsyncMethods-${optimization}")
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
    -c "${TOOLCHAIN_SOURCE_DIR}/Tests/ObjectiveCTests/AsyncMethods.swift" -${optimization}
    -target ${target} -sdk "${sdk}" -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift"
    -parse-as-library -swift-version 6 -module-name Fixture
    -enable-upcoming-feature NonisolatedNonsendingByDefault
    -module-cache-path "${TOOLCHAIN_TEST_ROOT}/ModuleCache" -o "${program}.o"
    RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
  if(NOT status EQUAL 0 OR NOT EXISTS "${program}.o")
    message(FATAL_ERROR "The packaged compiler could not compile the asynchronous methods with \
-${optimization}. ${status} ${diagnostics}")
  endif()
  execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target ${target}
    "${program}.o" "-L${sdk}/usr/lib/swift"
    "-L${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift/iphonesimulator"
    -Wl,-rpath,/usr/lib/swift -o "${program}" COMMAND_ERROR_IS_FATAL ANY)
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${program}"
    RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error)
  if(NOT status EQUAL 0)
    message(FATAL_ERROR "The program with asynchronous methods failed after a build with \
-${optimization}. ${status} ${error}")
  endif()
endforeach()
message(STATUS "Asynchronous methods receive the right values and run on the right actor.")
