# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler prints the
# optimized code of functions that create objects, and each object must be where the comments of the
# source say. An unpatched compiler puts objects with a written deinit on the stack.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the stack object check.")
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

set(frontend xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}" -O -parse-as-library
  -target arm64-apple-ios26.0-simulator -sdk "${sdk}" -swift-version 6
  -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift"
  -module-cache-path "${TOOLCHAIN_TEST_ROOT}/module-cache")
set(tests "${TOOLCHAIN_SOURCE_DIR}/Tests/CodegenTests")
execute_process(COMMAND ${frontend} -emit-module "${tests}/StackObjectsModule.swift"
  -module-name StackObjectsModule -o "${TOOLCHAIN_TEST_ROOT}/StackObjectsModule.swiftmodule"
  RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error)
if(NOT status EQUAL 0)
  message(FATAL_ERROR "The packaged compiler could not build the module. ${status} ${output} ${error}")
endif()
execute_process(COMMAND ${frontend} -emit-sil "${tests}/StackObjects.swift" -module-name Fixture
  -I "${TOOLCHAIN_TEST_ROOT}" -o "${TOOLCHAIN_TEST_ROOT}/StackObjects.sil"
  RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error)
if(NOT status EQUAL 0)
  message(FATAL_ERROR "The packaged compiler could not compile the objects. ${status} ${output} ${error}")
endif()

file(READ "${TOOLCHAIN_TEST_ROOT}/StackObjects.sil" code)
file(STRINGS "${tests}/StackObjects.swift" expectations REGEX "^// (stack|heap) in [A-Za-z]+: ")
list(LENGTH expectations count)
if(count EQUAL 0)
  message(FATAL_ERROR "The source names no objects.")
endif()
set(failures "")
foreach(expectation IN LISTS expectations)
  string(REGEX MATCH "^// (stack|heap) in ([A-Za-z]+): (.*)$" match "${expectation}")
  set(place "${CMAKE_MATCH_1}")
  set(function "${CMAKE_MATCH_2}")
  set(class "${CMAKE_MATCH_3}")
  string(FIND "${code}" "@${function} : " start)
  string(FIND "${code}" "} // end sil function '${function}'" end)
  if(start LESS 0 OR end LESS start)
    string(APPEND failures "\n  ${function} is not in the code")
    continue()
  endif()
  math(EXPR length "${end} - ${start}")
  string(SUBSTRING "${code}" ${start} ${length} body)
  set(found "nowhere")
  if(body MATCHES "= alloc_ref [^\n]*[$]${class}[ \n]")
    set(found heap)
    if(CMAKE_MATCH_0 MATCHES "\\[stack\\]")
      set(found stack)
    endif()
  endif()
  if(NOT found STREQUAL place)
    string(APPEND failures "\n  ${class} in ${function} is expected on the ${place} and is ${found}")
  endif()
endforeach()
if(failures)
  message(FATAL_ERROR "Some objects are in the wrong place.${failures}")
endif()
message(STATUS "${count} objects are on the stack or on the heap as their classes require.")
