get_filename_component(TOOLCHAIN_REPOSITORY_ROOT "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
set(TOOLCHAIN_LOCK_FILE "${TOOLCHAIN_REPOSITORY_ROOT}/Toolchain.lock.json")
file(READ "${TOOLCHAIN_LOCK_FILE}" TOOLCHAIN_INPUTS)
string(JSON TOOLCHAIN_SCHEMA GET "${TOOLCHAIN_INPUTS}" schemaVersion)
string(JSON TOOLCHAIN_SWIFT_VERSION GET "${TOOLCHAIN_INPUTS}" swiftVersion)
string(JSON TOOLCHAIN_COMPILER_HOST GET "${TOOLCHAIN_INPUTS}" compilerHost)
if(NOT TOOLCHAIN_SCHEMA EQUAL 1)
  message(FATAL_ERROR "The native recipes require toolchain input schema 1.")
endif()
if(NOT TOOLCHAIN_COMPILER_HOST MATCHES "^arm64-apple-ios([0-9]+\\.[0-9]+)$")
  message(FATAL_ERROR "The compiler host must be an arm64 iOS device target.")
endif()
set(TOOLCHAIN_DEPLOYMENT_TARGET "${CMAKE_MATCH_1}")
if(NOT DEFINED TOOLCHAIN_PLATFORM)
  set(TOOLCHAIN_PLATFORM device)
endif()
if(TOOLCHAIN_PLATFORM STREQUAL "device")
  set(TOOLCHAIN_APPLE_SDK iphoneos)
  set(TOOLCHAIN_SWIFT_SDK IOS)
  set(TOOLCHAIN_BUNDLE_PLATFORM iPhoneOS)
  set(TOOLCHAIN_MACHO_PLATFORM IOS)
  set(TOOLCHAIN_SLICE ios-arm64)
elseif(TOOLCHAIN_PLATFORM STREQUAL "simulator")
  string(APPEND TOOLCHAIN_COMPILER_HOST "-simulator")
  set(TOOLCHAIN_APPLE_SDK iphonesimulator)
  set(TOOLCHAIN_SWIFT_SDK IOS_SIMULATOR)
  set(TOOLCHAIN_BUNDLE_PLATFORM iPhoneSimulator)
  set(TOOLCHAIN_MACHO_PLATFORM IOSSIMULATOR)
  set(TOOLCHAIN_SLICE ios-arm64-simulator)
else()
  message(FATAL_ERROR "TOOLCHAIN_PLATFORM must be device or simulator.")
endif()
# Compiler lookups name Xcode's own toolchain, because the TOOLCHAINS variable can otherwise make
# xcrun return the clang of an installed Swift toolchain.
set(TOOLCHAIN_XCODE_TOOLCHAIN com.apple.dt.toolchain.XcodeDefault)
# The selected Xcode's C++ compiler version joins the native build identity. A different Xcode
# then builds in a separate directory instead of mixing objects from two compilers.
function(toolchain_native_compiler_identity output)
  execute_process(COMMAND xcrun --toolchain "${TOOLCHAIN_XCODE_TOOLCHAIN}" clang++ --version
    OUTPUT_VARIABLE version
    OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
  string(REGEX REPLACE "\n.*" "" version "${version}")
  set(${output} "${version}" PARENT_SCOPE)
endfunction()

file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/DisableImmediateExecution.patch"
  TOOLCHAIN_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/AppleFileSystemMetadata.patch"
  TOOLCHAIN_METADATA_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/RestrictedSwiftNativeProfile.patch"
  TOOLCHAIN_RESTRICTED_SWIFT_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TupleArgumentLabels.patch"
  TOOLCHAIN_TUPLE_LABELS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ExistentialMetatypeConformances.patch"
  TOOLCHAIN_METATYPE_CONFORMANCES_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/NoncopyableTypeCasts.patch"
  TOOLCHAIN_NONCOPYABLE_CASTS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/NoncopyableForcedCasts.patch"
  TOOLCHAIN_NONCOPYABLE_FORCED_CASTS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/InlinedCallFiles.patch"
  TOOLCHAIN_INLINED_CALLS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ObjectiveCAsyncThunks.patch"
  TOOLCHAIN_ASYNC_THUNKS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ResultBuilderClosureErrors.patch"
  TOOLCHAIN_BUILDER_ERRORS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/IndirectGuaranteedArguments.patch"
  TOOLCHAIN_INDIRECT_ARGUMENTS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ObjectiveCGenericCasts.patch"
  TOOLCHAIN_GENERIC_CASTS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ReferenceStorageComparison.patch"
  TOOLCHAIN_STORAGE_COMPARISON_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/CompletionResults.patch"
  TOOLCHAIN_COMPLETION_RESULTS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/MissingMemberErrors.patch"
  TOOLCHAIN_MISSING_MEMBERS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TypeSizeLimits.patch"
  TOOLCHAIN_TYPE_SIZES_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TypeSizeLimitOption.patch"
  TOOLCHAIN_TYPE_SIZE_OPTION_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/AlwaysWarnDeprecated.patch"
  TOOLCHAIN_ALWAYS_WARN_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ConstantRangeWarnings.patch"
  TOOLCHAIN_CONSTANT_RANGES_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TernaryFunctionErrors.patch"
  TOOLCHAIN_TERNARY_FUNCTIONS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/NumberConversionErrors.patch"
  TOOLCHAIN_NUMBER_CONVERSIONS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/StackArgumentSizes.patch"
  TOOLCHAIN_STACK_ARGUMENTS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/StackObjects.patch"
  TOOLCHAIN_STACK_OBJECTS_PATCH_SHA256)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/RestrictedLLVMNativeProfile.patch"
  TOOLCHAIN_RESTRICTED_LLVM_PATCH_SHA256)
string(JSON TOOLCHAIN_SOURCE_COUNT LENGTH "${TOOLCHAIN_INPUTS}" sources)
math(EXPR TOOLCHAIN_LAST_SOURCE "${TOOLCHAIN_SOURCE_COUNT} - 1")
set(TOOLCHAIN_SOURCE_NAMES "")
foreach(index RANGE ${TOOLCHAIN_LAST_SOURCE})
  string(JSON name GET "${TOOLCHAIN_INPUTS}" sources ${index} name)
  string(JSON repository GET "${TOOLCHAIN_INPUTS}" sources ${index} repository)
  string(JSON revision GET "${TOOLCHAIN_INPUTS}" sources ${index} revision)
  string(JSON checksum GET "${TOOLCHAIN_INPUTS}" sources ${index} archiveSHA256)
  string(LENGTH "${revision}" revision_length)
  string(LENGTH "${checksum}" checksum_length)
  if(NOT name MATCHES "^[a-z][a-z0-9-]*$" OR name IN_LIST TOOLCHAIN_SOURCE_NAMES
      OR NOT revision MATCHES "^[a-f0-9]+$" OR NOT revision_length EQUAL 40
      OR NOT checksum MATCHES "^[a-f0-9]+$" OR NOT checksum_length EQUAL 64)
    message(FATAL_ERROR "Source ${index} needs a unique name, full revision, and archive checksum.")
  endif()
  if(NOT repository MATCHES "^https://github.com/([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)\\.git$")
    message(FATAL_ERROR "Native archive preparation requires a public GitHub source URL.")
  endif()
  set(TOOLCHAIN_${name}_URL
    "https://codeload.github.com/${CMAKE_MATCH_1}/${CMAKE_MATCH_2}/tar.gz/${revision}")
  set(TOOLCHAIN_${name}_SHA256 "${checksum}")
  set(TOOLCHAIN_${name}_REPOSITORY "${repository}")
  set(TOOLCHAIN_${name}_REVISION "${revision}")
  set(identity "${name}-${revision}")
  set(patches "")
  if(name STREQUAL "swift")
    set(patches "${TOOLCHAIN_PATCH_SHA256}" "${TOOLCHAIN_RESTRICTED_SWIFT_PATCH_SHA256}"
      "${TOOLCHAIN_TUPLE_LABELS_PATCH_SHA256}" "${TOOLCHAIN_METATYPE_CONFORMANCES_PATCH_SHA256}"
      "${TOOLCHAIN_NONCOPYABLE_CASTS_PATCH_SHA256}"
      "${TOOLCHAIN_NONCOPYABLE_FORCED_CASTS_PATCH_SHA256}"
      "${TOOLCHAIN_INLINED_CALLS_PATCH_SHA256}" "${TOOLCHAIN_ASYNC_THUNKS_PATCH_SHA256}"
      "${TOOLCHAIN_BUILDER_ERRORS_PATCH_SHA256}" "${TOOLCHAIN_INDIRECT_ARGUMENTS_PATCH_SHA256}"
      "${TOOLCHAIN_GENERIC_CASTS_PATCH_SHA256}" "${TOOLCHAIN_STORAGE_COMPARISON_PATCH_SHA256}"
      "${TOOLCHAIN_COMPLETION_RESULTS_PATCH_SHA256}" "${TOOLCHAIN_MISSING_MEMBERS_PATCH_SHA256}"
      "${TOOLCHAIN_TYPE_SIZES_PATCH_SHA256}" "${TOOLCHAIN_TYPE_SIZE_OPTION_PATCH_SHA256}"
      "${TOOLCHAIN_ALWAYS_WARN_PATCH_SHA256}" "${TOOLCHAIN_CONSTANT_RANGES_PATCH_SHA256}"
      "${TOOLCHAIN_TERNARY_FUNCTIONS_PATCH_SHA256}" "${TOOLCHAIN_NUMBER_CONVERSIONS_PATCH_SHA256}"
      "${TOOLCHAIN_STACK_OBJECTS_PATCH_SHA256}")
  elseif(name STREQUAL "llvm-project")
    set(patches "${TOOLCHAIN_METADATA_PATCH_SHA256}" "${TOOLCHAIN_RESTRICTED_LLVM_PATCH_SHA256}"
      "${TOOLCHAIN_STACK_ARGUMENTS_PATCH_SHA256}")
  endif()
  # One digest stands for all patches, because the identity is a directory name and file systems
  # limit such a name to 255 characters.
  if(patches)
    string(SHA256 patches_digest "${patches}")
    string(APPEND identity "-${patches_digest}")
  endif()
  set(TOOLCHAIN_${name}_IDENTITY "${identity}")
  set(TOOLCHAIN_${name}_SOURCE "${TOOLCHAIN_SOURCE_ROOT}/${identity}")
  list(APPEND TOOLCHAIN_SOURCE_NAMES "${name}")
endforeach()

foreach(required swift llvm-project swift-cmark swift-syntax string-processing swift-foundation)
  if(NOT required IN_LIST TOOLCHAIN_SOURCE_NAMES)
    message(FATAL_ERROR "The native recipes require the ${required} source component.")
  endif()
endforeach()
set(TOOLCHAIN_SWIFT_SOURCE "${TOOLCHAIN_swift_SOURCE}")
set(TOOLCHAIN_LLVM_SOURCE "${TOOLCHAIN_llvm-project_SOURCE}")
set(TOOLCHAIN_CMARK_SOURCE "${TOOLCHAIN_swift-cmark_SOURCE}")
set(TOOLCHAIN_SYNTAX_SOURCE "${TOOLCHAIN_swift-syntax_SOURCE}")
set(TOOLCHAIN_REGEX_SOURCE "${TOOLCHAIN_string-processing_SOURCE}")
set(TOOLCHAIN_FOUNDATION_SOURCE "${TOOLCHAIN_swift-foundation_SOURCE}")
