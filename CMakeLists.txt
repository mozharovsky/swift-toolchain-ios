cmake_minimum_required(VERSION 3.27)
project(SwiftToolchainIOS LANGUAGES C CXX)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

option(TOOLCHAIN_ENABLE_COMPILER_BUILD "Create explicit upstream compiler build targets." OFF)
option(TOOLCHAIN_ENABLE_SANITIZERS "Instrument the small native contract tests." OFF)
include(CTest)

if(BUILD_TESTING)
  find_package(Threads REQUIRED)
  add_executable(CompilerBridgeContractTests
    Sources/CompilerBridge/SwiftCompilerBridge.cpp
    Tests/CompilerBridgeTests/ContractTests.cpp
    Tests/CompilerBridgeTests/TestBackend.cpp
    Tests/CompilerBridgeTests/HeaderCheck.c)
  target_include_directories(CompilerBridgeContractTests PRIVATE Sources/CompilerBridge)
  target_link_libraries(CompilerBridgeContractTests PRIVATE Threads::Threads)
  target_compile_options(CompilerBridgeContractTests PRIVATE -Wall -Wextra -Werror -Wpedantic)
  if(TOOLCHAIN_ENABLE_SANITIZERS)
    target_compile_options(CompilerBridgeContractTests PRIVATE
      -fsanitize=address,undefined -fno-omit-frame-pointer)
    target_link_options(CompilerBridgeContractTests PRIVATE -fsanitize=address,undefined)
  endif()
  add_test(NAME CompilerBridgeContract COMMAND CompilerBridgeContractTests)
  add_executable(CompletionRankingTests
    Sources/CompilerBridge/CompletionRanking.cpp
    Tests/CompilerBridgeTests/CompletionRankingTests.cpp)
  target_include_directories(CompletionRankingTests PRIVATE Sources/CompilerBridge)
  target_compile_options(CompletionRankingTests PRIVATE -Wall -Wextra -Werror -Wpedantic)
  if(TOOLCHAIN_ENABLE_SANITIZERS)
    target_compile_options(CompletionRankingTests PRIVATE
      -fsanitize=address,undefined -fno-omit-frame-pointer)
    target_link_options(CompletionRankingTests PRIVATE -fsanitize=address,undefined)
  endif()
  add_test(NAME CompletionRanking COMMAND CompletionRankingTests)
  add_executable(BundledPluginPolicyTests
    Sources/NativeProfile/BundledPluginPolicy.cpp
    Tests/NativeProfileTests/BundledPluginPolicyTests.cpp)
  target_include_directories(BundledPluginPolicyTests PRIVATE Sources/NativeProfile)
  target_compile_options(BundledPluginPolicyTests PRIVATE -Wall -Wextra -Werror -Wpedantic)
  if(TOOLCHAIN_ENABLE_SANITIZERS)
    target_compile_options(BundledPluginPolicyTests PRIVATE
      -fsanitize=address,undefined -fno-omit-frame-pointer)
    target_link_options(BundledPluginPolicyTests PRIVATE -fsanitize=address,undefined)
  endif()
  if(APPLE)
    set_target_properties(BundledPluginPolicyTests PROPERTIES MACOSX_BUNDLE TRUE
      MACOSX_BUNDLE_GUI_IDENTIFIER org.swift.toolchain.native-profile-tests)
    target_link_libraries(BundledPluginPolicyTests PRIVATE "-framework CoreFoundation")
  endif()
  add_test(NAME BundledPluginPolicy COMMAND BundledPluginPolicyTests)
  set_tests_properties(BundledPluginPolicy PROPERTIES TIMEOUT 20)
  set(native_profile_library_arguments)
  if(APPLE)
    add_test(NAME NativePlatforms
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/native-platform-tests"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/NativePlatforms.cmake")
    set_tests_properties(NativePlatforms PROPERTIES TIMEOUT 20)
    add_executable(AppleFileSystemMetadataTests
      Sources/AppleFileSystemMetadata/AppleFileSystemMetadata.cpp
      Tests/AppleFileSystemMetadataTests/ContractTests.cpp)
    target_include_directories(AppleFileSystemMetadataTests PRIVATE Sources/AppleFileSystemMetadata)
    target_compile_options(AppleFileSystemMetadataTests PRIVATE -Wall -Wextra -Werror -Wpedantic)
    target_link_libraries(AppleFileSystemMetadataTests PRIVATE "-framework CoreFoundation")
    add_test(NAME AppleFileSystemMetadata COMMAND AppleFileSystemMetadataTests)
    add_test(NAME LLVMFileSystemMetadataConfiguration
      COMMAND "${CMAKE_COMMAND}" -S "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/LLVMFixture"
        -B "${CMAKE_CURRENT_BINARY_DIR}/llvm-metadata-fixture"
        "-DCMAKE_PROJECT_LLVM_INCLUDE=${CMAKE_SOURCE_DIR}/CMake/IncludeAppleFileSystemMetadata.cmake")
    add_executable(MacroCallbackThreadingTests
      Sources/MacroBridge/MacroEntry.cpp Tests/MacroBridgeTests/ThreadingTests.cpp)
    target_include_directories(MacroCallbackThreadingTests PRIVATE Sources/MacroBridge)
    target_compile_options(MacroCallbackThreadingTests PRIVATE -Wall -Wextra -Werror -Wpedantic)
    add_test(NAME MacroCallbackThreading COMMAND MacroCallbackThreadingTests)
    set_tests_properties(MacroCallbackThreading PROPERTIES TIMEOUT 20)
    find_program(TOOLCHAIN_XCRUN NAMES xcrun REQUIRED)
    add_library(AllowedNativeImportFixture SHARED Tests/NativeProfileTests/ImportFixture.c)
    add_library(ForbiddenNativeImportFixture SHARED Tests/NativeProfileTests/ImportFixture.c)
    target_compile_definitions(ForbiddenNativeImportFixture PRIVATE TOOLCHAIN_TEST_FORBIDDEN_IMPORT=1)
    foreach(target AllowedNativeImportFixture ForbiddenNativeImportFixture)
      target_compile_options(${target} PRIVATE -Wall -Wextra -Werror -Wpedantic)
    endforeach()
    set(native_profile_library_arguments
      "-DTEST_ALLOWED_LIBRARY=$<TARGET_FILE:AllowedNativeImportFixture>"
      "-DTEST_FORBIDDEN_LIBRARY=$<TARGET_FILE:ForbiddenNativeImportFixture>")
    add_library(NativeSymbolFixture SHARED Tests/ArtifactPackagingTests/LocalSymbols.c)
    target_compile_options(NativeSymbolFixture PRIVATE -O0 -Wall -Wextra -Werror -Wpedantic)
    add_executable(StrippedLibraryTests Tests/ArtifactPackagingTests/LibraryLoadTests.cpp)
    target_compile_options(StrippedLibraryTests PRIVATE -Wall -Wextra -Werror -Wpedantic)
    add_test(NAME StripNativeSymbols COMMAND "${CMAKE_COMMAND}"
      "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/strip-symbol-tests"
      "-DTOOLCHAIN_TEST_LIBRARY=$<TARGET_FILE:NativeSymbolFixture>"
      "-DTOOLCHAIN_TEST_LOADER=$<TARGET_FILE:StrippedLibraryTests>"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/StripNativeSymbols.cmake")
    set_tests_properties(StripNativeSymbols PROPERTIES TIMEOUT 20)
    add_test(NAME RepeatableArchives COMMAND "${CMAKE_COMMAND}"
      "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/repeatable-archive-tests"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/RepeatableArchives.cmake")
    set_tests_properties(RepeatableArchives PROPERTIES TIMEOUT 20)
    # The fixture defines every listed function and one more, which only the list can hide.
    include("${CMAKE_SOURCE_DIR}/CMake/BridgeExports.cmake")
    toolchain_bridge_exports(bridge_functions)
    set(bridge_fixture "int unlisted_function(void) { return 0; }\n")
    foreach(symbol IN LISTS bridge_functions)
      string(SUBSTRING "${symbol}" 1 -1 function)
      string(APPEND bridge_fixture "int ${function}(void) { return 0; }\n")
    endforeach()
    file(CONFIGURE OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/BridgeExports.c"
      CONTENT "${bridge_fixture}" @ONLY)
    foreach(target ListedExportsFixture UnlistedExportsFixture)
      add_library(${target} SHARED "${CMAKE_CURRENT_BINARY_DIR}/BridgeExports.c")
    endforeach()
    target_link_options(ListedExportsFixture PRIVATE
      "LINKER:-exported_symbols_list,${TOOLCHAIN_BRIDGE_EXPORTS_FILE}")
    set(bridge_export_arguments
      "-DTOOLCHAIN_TEST_LISTED_LIBRARY=$<TARGET_FILE:ListedExportsFixture>"
      "-DTOOLCHAIN_TEST_UNLISTED_LIBRARY=$<TARGET_FILE:UnlistedExportsFixture>")
    file(GLOB_RECURSE native_sources CONFIGURE_DEPENDS
      "${CMAKE_SOURCE_DIR}/Sources/CompilerBridge/*.cpp"
      "${CMAKE_SOURCE_DIR}/Sources/CompilerBridge/*.h"
      "${CMAKE_SOURCE_DIR}/Sources/MacroBridge/*.cpp"
      "${CMAKE_SOURCE_DIR}/Sources/MacroBridge/*.h"
      "${CMAKE_SOURCE_DIR}/Sources/NativeProfile/*.cpp"
      "${CMAKE_SOURCE_DIR}/Sources/NativeProfile/*.h"
      "${CMAKE_SOURCE_DIR}/Tests/NativeProfileTests/*.cpp"
      "${CMAKE_SOURCE_DIR}/Tests/NativeProfileTests/*.c"
      "${CMAKE_SOURCE_DIR}/Tests/ArtifactPackagingTests/*.c"
      "${CMAKE_SOURCE_DIR}/Tests/ArtifactPackagingTests/*.cpp"
      "${CMAKE_SOURCE_DIR}/Sources/AppleFileSystemMetadata/*.cpp"
      "${CMAKE_SOURCE_DIR}/Sources/AppleFileSystemMetadata/*.h"
      "${CMAKE_SOURCE_DIR}/Tests/AppleFileSystemMetadataTests/*.cpp"
      "${CMAKE_SOURCE_DIR}/Tests/MacroBridgeTests/*.cpp"
      "${CMAKE_SOURCE_DIR}/Tests/CompilerBridgeTests/*.cpp"
      "${CMAKE_SOURCE_DIR}/Tests/CompilerBridgeTests/*.h"
      "${CMAKE_SOURCE_DIR}/Tests/CompilerBridgeTests/*.c")
    add_test(NAME NativeSourceFormatting
      COMMAND "${TOOLCHAIN_XCRUN}" clang-format --dry-run --Werror ${native_sources})
  endif()
  add_test(NAME SwiftReleaseIdentity
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/SwiftRelease.cmake")
  add_test(NAME BridgeExports
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      ${bridge_export_arguments}
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/BridgeExports.cmake")
  add_test(NAME UpstreamPatchContexts
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/PatchContexts.cmake")
  add_test(NAME CompilerConfigurationInputs
    COMMAND "${CMAKE_COMMAND}"
      "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/configuration-input-tests"
      "-DTOOLCHAIN_TEST_GENERATOR=${CMAKE_GENERATOR}"
      "-DTOOLCHAIN_TEST_MAKE_PROGRAM=${CMAKE_MAKE_PROGRAM}"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/ConfigurationInputs.cmake")
  add_test(NAME CompilerSourceCache
    COMMAND "${CMAKE_COMMAND}"
      "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/source-cache-tests"
      "-DTOOLCHAIN_TEST_GENERATOR=${CMAKE_GENERATOR}"
      "-DTOOLCHAIN_TEST_MAKE_PROGRAM=${CMAKE_MAKE_PROGRAM}"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/SourceCache.cmake")
  set_tests_properties(CompilerSourceCache PROPERTIES TIMEOUT 20)
  add_test(NAME CompilerBridgeConfiguration
    COMMAND "${CMAKE_COMMAND}"
      -S "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/BridgeFixture"
      -B "${CMAKE_CURRENT_BINARY_DIR}/bridge-configure-fixture"
      -G "${CMAKE_GENERATOR}"
      "-DCMAKE_MAKE_PROGRAM=${CMAKE_MAKE_PROGRAM}"
      "-DCMAKE_PROJECT_Swift_INCLUDE=${CMAKE_SOURCE_DIR}/CMake/IncludeBridge.cmake"
      "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}")
  add_test(NAME ArtifactMetadata
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/ArtifactMetadata.cmake")
  if(TOOLCHAIN_TEST_LLC)
    add_test(NAME WebAssemblyStackify
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_LLC=${TOOLCHAIN_TEST_LLC}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/stackify-tests"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/WebAssemblyStackify.cmake")
  endif()
  if(APPLE AND TOOLCHAIN_TEST_FRAMEWORKS AND TOOLCHAIN_TEST_SIMULATOR AND TOOLCHAIN_BOOTSTRAP_ROOT)
    add_test(NAME Arm64Objects
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/arm64-object-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/Arm64Objects.cmake")
    add_test(NAME AnnotationLocations
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/annotation-location-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/AnnotationLocations.cmake")
    add_test(NAME CompletionRows
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/completion-row-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/CompletionRows.cmake")
    add_test(NAME ObjectiveCMethods
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/objective-c-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/ObjectiveCMethods.cmake")
    add_test(NAME BuildReferences
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/build-reference-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/BuildReferences.cmake")
    add_test(NAME ObjectiveCAsyncMethods
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/async-method-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/ObjectiveCAsyncMethods.cmake")
    add_test(NAME ObjectiveCGenericCasts
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/generic-cast-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/ObjectiveCGenericCasts.cmake")
    add_test(NAME ResultBuilderClosures
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/result-builder-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/ResultBuilderClosures.cmake")
    foreach(fixture WeakMembers MissingMembers)
      add_test(NAME "${fixture}"
        COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
          "-DTOOLCHAIN_TEST_FIXTURE=${fixture}"
          "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/marked-error-tests/${fixture}"
          "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
          "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
          "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
          -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/MarkedErrors.cmake")
    endforeach()
    add_test(NAME TypeSizes
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/type-size-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/TypeSizes.cmake")
    add_test(NAME DeprecatedUses
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/deprecated-use-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/DeprecatedUses.cmake")
    add_test(NAME IndirectArguments
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/indirect-argument-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/IndirectArguments.cmake")
    add_test(NAME InlinedCallFiles
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/inlined-call-tests"
        "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
        "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/InlinedCallFiles.cmake")
    set_tests_properties(Arm64Objects AnnotationLocations ObjectiveCMethods
      ObjectiveCAsyncMethods ObjectiveCGenericCasts ResultBuilderClosures IndirectArguments
      InlinedCallFiles WeakMembers MissingMembers TypeSizes DeprecatedUses CompletionRows
      BuildReferences
      PROPERTIES TIMEOUT 300)
    if(TOOLCHAIN_TEST_WASM_SDK)
      add_test(NAME ExistentialMetatypeCasts
        COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
          "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/existential-metatype-tests"
          "-DTOOLCHAIN_TEST_FRAMEWORKS=${TOOLCHAIN_TEST_FRAMEWORKS}"
          "-DTOOLCHAIN_TEST_SIMULATOR=${TOOLCHAIN_TEST_SIMULATOR}"
          "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
          "-DTOOLCHAIN_TEST_WASM_SDK=${TOOLCHAIN_TEST_WASM_SDK}"
          -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/ExistentialMetatypeCasts.cmake")
      set_tests_properties(ExistentialMetatypeCasts PROPERTIES TIMEOUT 300)
    endif()
  endif()
  add_test(NAME GuestBuiltins
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/guest-builtins-tests"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/GuestBuiltins.cmake")
  add_test(NAME GuestFoundation
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/guest-foundation-tests"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/GuestFoundation.cmake")
  add_test(NAME PayloadCodecToolchain
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/payload-codec-tests"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/PayloadCodec.cmake")
  set_tests_properties(PayloadCodecToolchain PROPERTIES TIMEOUT 20)
  add_test(NAME PayloadEncoding
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/payload-encoding-tests"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/PayloadEncoding.cmake")
  add_test(NAME ProducerCacheManifest
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/cache-manifest-tests"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/CacheManifest.cmake")
  add_test(NAME FoundationMacroSources
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/foundation-macro-tests"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/FoundationMacros.cmake")
  if(APPLE AND TOOLCHAIN_TEST_FOUNDATION_SOURCE AND TOOLCHAIN_BOOTSTRAP_ROOT)
    add_test(NAME FoundationMacroTargets
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/foundation-target-tests"
        "-DTOOLCHAIN_FOUNDATION_SOURCE=${TOOLCHAIN_TEST_FOUNDATION_SOURCE}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/FoundationMacroTargets.cmake")
    set_tests_properties(FoundationMacroTargets PROPERTIES TIMEOUT 300)
  endif()
  if(APPLE AND TOOLCHAIN_TEST_SWIFT_SOURCE AND TOOLCHAIN_BOOTSTRAP_ROOT)
    add_test(NAME ObservationMacroPaths
      COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
        "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/observation-path-tests"
        "-DTOOLCHAIN_SWIFT_SOURCE=${TOOLCHAIN_TEST_SWIFT_SOURCE}"
        "-DTOOLCHAIN_BOOTSTRAP_ROOT=${TOOLCHAIN_BOOTSTRAP_ROOT}"
        -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/ObservationMacroPaths.cmake")
    set_tests_properties(ObservationMacroPaths PROPERTIES TIMEOUT 300)
  endif()
  add_test(NAME ArtifactNotices
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/notice-tests"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/Notices.cmake")
  add_test(NAME ArtifactNoticeSource
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      "-DTOOLCHAIN_TEST_ROOT=${CMAKE_CURRENT_BINARY_DIR}/notice-source-tests"
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/NoticeSource.cmake")
  add_test(NAME NativeProfileImports
    COMMAND "${CMAKE_COMMAND}" "-DTOOLCHAIN_SOURCE_DIR=${CMAKE_SOURCE_DIR}"
      ${native_profile_library_arguments}
      -P "${CMAKE_SOURCE_DIR}/Tests/CMakeTests/NativeProfile.cmake")
  set_tests_properties(CompilerBridgeContract CompilerConfigurationInputs
    CompilerBridgeConfiguration PROPERTIES TIMEOUT 20)
endif()

if(TOOLCHAIN_ENABLE_COMPILER_BUILD)
  include(CMake/CompilerBuild.cmake)
endif()
