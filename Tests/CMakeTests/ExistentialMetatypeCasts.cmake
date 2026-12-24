# The check runs the packaged simulator compiler in a booted iOS Simulator. The compiler builds casts
# to existential metatypes for arm64 iOS and for WebAssembly with optimization. An unpatched compiler
# crashes on the casts of copyable types. The programs with noncopyable types also run, because an
# unpatched compiler can accept a cast that lets the program copy such a value.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT
    TOOLCHAIN_TEST_WASM_SDK)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the existential metatype check.")
  endif()
endforeach()
if(NOT EXISTS "${TOOLCHAIN_TEST_FRAMEWORKS}/SwiftCompilerBridge.framework/SwiftCompilerBridge")
  message(FATAL_ERROR "TOOLCHAIN_TEST_FRAMEWORKS must name the packaged simulator frameworks.")
endif()
if(NOT EXISTS "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" OR NOT DEFINED TOOLCHAIN_TEST_ROOT)
  message(FATAL_ERROR "Set TOOLCHAIN_BOOTSTRAP_ROOT to the pinned Swift toolchain usr directory.")
endif()
set(wasm_resources "${TOOLCHAIN_TEST_WASM_SDK}/swift.xctoolchain/usr/lib/swift_static")
if(NOT EXISTS "${wasm_resources}" OR NOT EXISTS "${TOOLCHAIN_TEST_WASM_SDK}/WASI.sdk")
  message(FATAL_ERROR "TOOLCHAIN_TEST_WASM_SDK must name the SDK's wasm32-unknown-wasip1 directory.")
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

# The compiler warns that some casts of the fixtures always succeed or always fail. These casts are
# what the check is about, so warnings are not errors.
set(language_arguments -swift-version 6 -strict-concurrency=complete)
set(arm64_arguments -target arm64-apple-ios26.0 -sdk "${TOOLCHAIN_TEST_ROOT}/sdk"
  -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift")
set(wasm32_arguments -target "${TOOLCHAIN_PROGRAM_TARGET}" -disable-objc-interop
  -sdk "${TOOLCHAIN_TEST_WASM_SDK}/WASI.sdk" -resource-dir "${wasm_resources}")
# The compiler orders the protocols of an existential type by module name. A module before Swift in
# the alphabet would place its own protocol first and hide the missing conformance to Copyable.
set(module Tests)
foreach(architecture arm64 wasm32)
  foreach(optimization O Osize)
    set(object "${TOOLCHAIN_TEST_ROOT}/${architecture}-${optimization}.o")
    execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
      -c "${TOOLCHAIN_SOURCE_DIR}/Tests/CodegenTests/ExistentialMetatypeCasts.swift"
      ${${architecture}_arguments} ${language_arguments} -${optimization} -parse-as-library
      -module-name ${module}
      -module-cache-path "${TOOLCHAIN_TEST_ROOT}/${architecture}-cache" -o "${object}"
      RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error)
    if(NOT status EQUAL 0 OR NOT EXISTS "${object}")
      message(FATAL_ERROR "The packaged compiler could not compile the casts for ${architecture} \
with -${optimization}. ${status} ${output} ${error}")
    endif()
  endforeach()
endforeach()

execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" --show-sdk-path
  OUTPUT_VARIABLE sdk OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
set(arm64_arguments -target arm64-apple-ios26.0-simulator -sdk "${sdk}"
  -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift")
set(arm64_link xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target arm64-apple-ios26.0-simulator
  "-L${sdk}/usr/lib/swift" "-L${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift/iphonesimulator"
  -Wl,-rpath,/usr/lib/swift)
set(arm64_run xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}")
set(wasm32_link "${TOOLCHAIN_BOOTSTRAP_ROOT}/bin/swiftc" -target "${TOOLCHAIN_PROGRAM_TARGET}"
  -sdk "${TOOLCHAIN_TEST_WASM_SDK}/WASI.sdk" -tools-directory "${TOOLCHAIN_BOOTSTRAP_ROOT}/bin"
  -use-ld=lld -resource-dir "${wasm_resources}" -static-stdlib
  -Xclang-linker -resource-dir -Xclang-linker "${wasm_resources}/clang")
set(wasm32_run "${TOOLCHAIN_BOOTSTRAP_ROOT}/bin/wasmkit" run)

# Compiles a program for both targets and runs it. The second argument tells whether the program has
# to end normally or to trap, the third one is a pattern for its output, and the others are the
# optimization levels. A program that traps ends normally at every other place.
function(check_program name expected pattern)
  foreach(architecture arm64 wasm32)
    foreach(optimization IN LISTS ARGN)
      set(program "${TOOLCHAIN_TEST_ROOT}/${name}-${architecture}-${optimization}")
      execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${tool}"
        -c "${TOOLCHAIN_SOURCE_DIR}/Tests/CodegenTests/${name}.swift" ${${architecture}_arguments}
        ${language_arguments} -${optimization} -module-name ${module}
        -module-cache-path "${TOOLCHAIN_TEST_ROOT}/${architecture}-program-cache" -o "${program}.o"
        RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error)
      if(NOT status EQUAL 0)
        message(FATAL_ERROR "The packaged compiler could not compile ${name}.swift for \
${architecture} with -${optimization}. ${status} ${output} ${error}")
      endif()
      execute_process(COMMAND ${${architecture}_link} "${program}.o" -o "${program}"
        COMMAND_ERROR_IS_FATAL ANY)
      execute_process(COMMAND ${${architecture}_run} "${program}"
        RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error)
      if(status EQUAL 0)
        set(ending ends)
      elseif("${status} ${error}" MATCHES "signal 5: Trace/BPT trap|Trap: ")
        set(ending traps)
      else()
        set(ending fails)
      endif()
      if(NOT ending STREQUAL expected OR NOT output MATCHES "${pattern}")
        message(FATAL_ERROR "The program ${name}.swift ${ending} for ${architecture} with \
-${optimization}. ${status} ${output} ${error}")
      endif()
    endforeach()
  endforeach()
endfunction()
check_program(NoncopyableTypeCasts ends "^6\n$" Onone O Osize)
check_program(NoncopyableGenericCast ends "^refused\n$" O Osize)
check_program(NoncopyableGenericCast traps "" Onone)
check_program(NoncopyableForcedCast traps "" Onone O Osize)
check_program(NoncopyableRuntimeCast traps "" Onone O Osize)
message(STATUS "The packaged compiler built the casts to existential metatypes for both targets.")
