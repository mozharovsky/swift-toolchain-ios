# The check compiles the patched Foundation macros with the bootstrap release for this machine. The
# expansions must name Foundation for Apple platforms and FoundationEssentials for WebAssembly.
if(NOT IS_DIRECTORY "${TOOLCHAIN_FOUNDATION_SOURCE}" OR NOT DEFINED TOOLCHAIN_TEST_ROOT)
  message(FATAL_ERROR "Set TOOLCHAIN_FOUNDATION_SOURCE to the pinned swift-foundation source.")
endif()
if(NOT EXISTS "${TOOLCHAIN_BOOTSTRAP_ROOT}/bin/swiftc")
  message(FATAL_ERROR "Set TOOLCHAIN_BOOTSTRAP_ROOT to the pinned Swift toolchain usr directory.")
endif()
include("${TOOLCHAIN_SOURCE_DIR}/CMake/FoundationMacros.cmake")
file(REMOVE_RECURSE "${TOOLCHAIN_TEST_ROOT}")
toolchain_foundation_macro_sources(sources)
toolchain_copy_foundation_macros("${TOOLCHAIN_TEST_ROOT}" ${sources})
list(TRANSFORM sources PREPEND "${TOOLCHAIN_TEST_ROOT}/")

execute_process(COMMAND xcrun --sdk macosx --show-sdk-path
  OUTPUT_VARIABLE sdk OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
set(host "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift/host")
set(tests "${TOOLCHAIN_TEST_ROOT}/TargetModuleTests")
execute_process(COMMAND "${CMAKE_COMMAND}" -E env "SDKROOT=${sdk}"
  "${TOOLCHAIN_BOOTSTRAP_ROOT}/bin/swiftc" -sdk "${sdk}" -parse-as-library
  ${TOOLCHAIN_FOUNDATION_MACRO_LANGUAGE} -module-name FoundationMacros
  -module-cache-path "${TOOLCHAIN_TEST_ROOT}/ModuleCache"
  -I "${host}" -L "${host}" -lSwiftSyntaxMacroExpansion -lSwiftParser
  -Xlinker -rpath -Xlinker "${host}" -o "${tests}" ${sources}
  "${TOOLCHAIN_SOURCE_DIR}/Tests/FoundationMacroTests/TargetModuleTests.swift"
  COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND "${tests}" RESULT_VARIABLE status OUTPUT_VARIABLE output
  ERROR_VARIABLE error)
if(NOT status EQUAL 0)
  message(FATAL_ERROR "A Foundation macro names the wrong module. ${output} ${error}")
endif()
message(STATUS "The Foundation macros name the module of each target.")
