set(TOOLCHAIN_PLATFORM device)
include("${CMAKE_CURRENT_LIST_DIR}/ArtifactInputs.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/ArtifactHelpers.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/BridgeExports.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/StripNativeSymbols.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/VerifyNativeProfile.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/RepeatableArchives.cmake")
if(NOT DEFINED TOOLCHAIN_ARTIFACT_OUTPUT OR NOT IS_ABSOLUTE "${TOOLCHAIN_ARTIFACT_OUTPUT}")
  message(FATAL_ERROR "Set TOOLCHAIN_ARTIFACT_OUTPUT to a new absolute ignored output directory.")
endif()
if(EXISTS "${TOOLCHAIN_ARTIFACT_OUTPUT}")
  message(FATAL_ERROR "Choose a new artifact output directory to preserve existing archives.")
endif()
if(NOT TOOLCHAIN_ARTIFACT_VERSION MATCHES "^[0-9]+\\.[0-9]+\\.[0-9]+$")
  message(FATAL_ERROR "Set TOOLCHAIN_ARTIFACT_VERSION to three numeric release components.")
endif()
if(NOT DEFINED TOOLCHAIN_SIMULATOR_MACRO_OUTPUT)
  message(FATAL_ERROR "Provide TOOLCHAIN_SIMULATOR_MACRO_OUTPUT alongside device macro inputs.")
endif()
set(device_macro_output "${TOOLCHAIN_MACRO_OUTPUT}")
file(MAKE_DIRECTORY "${TOOLCHAIN_ARTIFACT_OUTPUT}/XCFrameworks"
  "${TOOLCHAIN_ARTIFACT_OUTPUT}/Archives")
# Both SDK slices receive the same rebuilt builtins, so packaging compiles them once.
include("${CMAKE_CURRENT_LIST_DIR}/GuestBuiltins.cmake")
toolchain_build_guest_builtins(TOOLCHAIN_GUEST_BUILTINS guest_builtins_compiler
  "${TOOLCHAIN_ARTIFACT_OUTPUT}/Work/GuestBuiltins")
# Both SDK slices also receive the same rebuilt FoundationEssentials objects.
include("${CMAKE_CURRENT_LIST_DIR}/GuestFoundation.cmake")
toolchain_build_guest_foundation(TOOLCHAIN_GUEST_FOUNDATION_MEMBERS guest_foundation_compiler
  "${TOOLCHAIN_ARTIFACT_OUTPUT}/Work/GuestFoundation")

# Each platform verifies its own native receipt before its libraries enter an XCFramework.
function(toolchain_prepare_platform platform macro_output)
  set(TOOLCHAIN_PLATFORM "${platform}")
  set(TOOLCHAIN_MACRO_OUTPUT "${macro_output}")
  include("${CMAKE_CURRENT_LIST_DIR}/PrepareNativeFrameworks.cmake")
  set(${platform}_names "${names}" PARENT_SCOPE)
  set(${platform}_compiler "${TOOLCHAIN_NATIVE_COMPILER}" PARENT_SCOPE)
  set(${platform}_replaced_builtins "${TOOLCHAIN_REPLACED_BUILTINS_SHA256}" PARENT_SCOPE)
  set(${platform}_builtin_symbols "${TOOLCHAIN_GUEST_BUILTIN_SYMBOLS}" PARENT_SCOPE)
  set(${platform}_replaced_foundation "${TOOLCHAIN_REPLACED_FOUNDATION_SHA256}" PARENT_SCOPE)
  set(${platform}_foundation "${TOOLCHAIN_GUEST_FOUNDATION_SHA256}" PARENT_SCOPE)
endfunction()
toolchain_prepare_platform(device "${device_macro_output}")
toolchain_prepare_platform(simulator "${TOOLCHAIN_SIMULATOR_MACRO_OUTPUT}")
if(NOT device_names STREQUAL simulator_names)
  message(FATAL_ERROR "Device and simulator framework inventories must match.")
endif()
if(NOT device_compiler STREQUAL simulator_compiler)
  message(FATAL_ERROR "Device and simulator libraries must come from the same native compiler.")
endif()
if(NOT device_replaced_builtins STREQUAL simulator_replaced_builtins
    OR NOT device_builtin_symbols STREQUAL simulator_builtin_symbols)
  message(FATAL_ERROR "Device and simulator SDK slices must replace the same builtins archive.")
endif()
toolchain_guest_builtins_record(guest_builtins_record "${TOOLCHAIN_GUEST_BUILTINS}"
  "${guest_builtins_compiler}" "${device_replaced_builtins}" "${device_builtin_symbols}")
if(NOT device_replaced_foundation STREQUAL simulator_replaced_foundation
    OR NOT device_foundation STREQUAL simulator_foundation)
  message(FATAL_ERROR "Device and simulator SDK slices must hold the same FoundationEssentials archive.")
endif()
toolchain_guest_foundation_record(guest_foundation_record "${device_foundation}"
  "${guest_foundation_compiler}" "${device_replaced_foundation}"
  "${TOOLCHAIN_GUEST_FOUNDATION_MEMBERS}")
set(names "${device_names}")
set(macro_sdk "${TOOLCHAIN_ARTIFACT_OUTPUT}/Development/MacroBuildSupport")
set(macro_sdk_archive "${TOOLCHAIN_ARTIFACT_OUTPUT}/Archives/MacroBuildSupport.zip")
execute_process(COMMAND "${CMAKE_COMMAND}" -E env TZ=UTC git -C "${TOOLCHAIN_REPOSITORY_ROOT}"
  show -s --format=%cd --date=format-local:%Y%m%d%H%M.%S HEAD
  OUTPUT_VARIABLE archive_time OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
toolchain_write_archive("${macro_sdk}" "${macro_sdk_archive}" "${archive_time}")
file(SHA256 "${macro_sdk_archive}" macro_sdk_checksum)
file(SIZE "${macro_sdk_archive}" macro_sdk_bytes)
set(macro_sdk_record "{\"archive\":\"MacroBuildSupport.zip\",\"checksum\":\"${macro_sdk_checksum}\",\"archiveBytes\":${macro_sdk_bytes}}")

set(artifacts "[]")
set(index 0)
set(package_targets "")
set(product_targets "")
foreach(name IN LISTS names)
  set(framework_arguments "")
  set(slices "[]")
  set(slice_index 0)
  foreach(slice ios-arm64 ios-arm64-simulator)
    set(framework "${TOOLCHAIN_ARTIFACT_OUTPUT}/Frameworks/${slice}/${name}.framework")
    # The names must leave the library before it is stripped.
    toolchain_copy_native_symbols("${framework}/${name}"
      "${TOOLCHAIN_ARTIFACT_OUTPUT}/LibrarySymbols/${slice}/${name}.framework.dSYM")
    toolchain_strip_native_symbols("${framework}/${name}")
    toolchain_verify_native_profile("${framework}/${name}")
    if(name STREQUAL "SwiftCompilerBridge")
      toolchain_verify_bridge_exports("${framework}/${name}")
      toolchain_verify_clang_revision("${framework}/${name}" "${guest_builtins_compiler}")
    endif()
    file(SHA256 "${framework}/${name}" binary_checksum)
    file(SIZE "${framework}/${name}" binary_bytes)
    set(host "${TOOLCHAIN_COMPILER_HOST}")
    if(slice STREQUAL "ios-arm64-simulator")
      string(APPEND host "-simulator")
    endif()
    set(slice_record "{\"identifier\":\"${slice}\",\"compilerHost\":\"${host}\",\"binaryChecksum\":\"${binary_checksum}\",\"binaryBytes\":${binary_bytes}}")
    string(JSON slices SET "${slices}" ${slice_index} "${slice_record}")
    math(EXPR slice_index "${slice_index} + 1")
    list(APPEND framework_arguments -framework "${framework}")
  endforeach()
  set(xcframework "${TOOLCHAIN_ARTIFACT_OUTPUT}/XCFrameworks/${name}.xcframework")
  execute_process(COMMAND xcodebuild -create-xcframework ${framework_arguments}
    -output "${xcframework}" COMMAND_ERROR_IS_FATAL ANY)
  set(archive "${TOOLCHAIN_ARTIFACT_OUTPUT}/Archives/${name}.zip")
  toolchain_sort_xcframework("${xcframework}")
  toolchain_write_archive("${xcframework}" "${archive}" "${archive_time}")
  file(SHA256 "${archive}" checksum)
  file(SIZE "${archive}" bytes)
  set(record "{}")
  foreach(field name archive)
    if(field STREQUAL "name")
      set(value "${name}")
    else()
      set(value "${name}.zip")
    endif()
    toolchain_json_string(json_value "${value}")
    string(JSON record SET "${record}" "${field}" "${json_value}")
  endforeach()
  string(JSON record SET "${record}" checksum "\"${checksum}\"")
  string(JSON record SET "${record}" archiveBytes "${bytes}")
  string(JSON record SET "${record}" slices "${slices}")
  string(JSON artifacts SET "${artifacts}" ${index} "${record}")
  math(EXPR index "${index} + 1")
  string(APPEND package_targets "        .binaryTarget(name: \"${name}\", path: \"XCFrameworks/${name}.xcframework\"),\n")
  string(APPEND product_targets "\"${name}\", ")
endforeach()
set(symbols_archive "${TOOLCHAIN_ARTIFACT_OUTPUT}/Archives/LibrarySymbols.zip")
toolchain_write_archive("${TOOLCHAIN_ARTIFACT_OUTPUT}/LibrarySymbols" "${symbols_archive}"
  "${archive_time}")
file(SHA256 "${symbols_archive}" symbols_checksum)
file(SIZE "${symbols_archive}" symbols_bytes)
set(symbols_record "{\"archive\":\"LibrarySymbols.zip\",\"checksum\":\"${symbols_checksum}\",\"archiveBytes\":${symbols_bytes}}")
execute_process(COMMAND git -C "${TOOLCHAIN_REPOSITORY_ROOT}" rev-parse HEAD
  OUTPUT_VARIABLE producer_revision OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND git -C "${TOOLCHAIN_REPOSITORY_ROOT}" status --porcelain --untracked-files=normal
  OUTPUT_VARIABLE producer_changes COMMAND_ERROR_IS_FATAL ANY)
set(producer_dirty false)
if(NOT producer_changes STREQUAL "")
  set(producer_dirty true)
endif()
toolchain_bridge_abi(bridge_abi)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/BundledMacroLibraries.patch" bundled_macro_patch)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Licenses/SDKNotices.json" notices_checksum)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Sources/MacroBridge/MacroEntry.cpp" adapter_checksum)
file(SHA256 "${TOOLCHAIN_LOCK_FILE}" lock_checksum)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/MainActorMacroEntry.patch" macro_patch_checksum)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/PredicateStringComparisons.patch"
  predicate_patch_checksum)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/FoundationMacroTarget.patch"
  foundation_target_patch_checksum)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ObservationSourcePaths.patch"
  observation_patch_checksum)
file(WRITE "${TOOLCHAIN_ARTIFACT_OUTPUT}/ArtifactManifest.json"
  "{\n  \"schemaVersion\": 2,\n  \"version\": \"${TOOLCHAIN_ARTIFACT_VERSION}\",\n"
  "  \"bridgeABI\": ${bridge_abi},\n  \"compilerHost\": \"${TOOLCHAIN_COMPILER_HOST}\",\n"
  "  \"programTarget\": \"${TOOLCHAIN_PROGRAM_TARGET}\",\n"
  "  \"configurationSHA256\": \"${lock_checksum}\",\n"
  "  \"frontendPatchSHA256\": \"${TOOLCHAIN_PATCH_SHA256}\",\n"
  "  \"filesystemMetadataPatchSHA256\": \"${TOOLCHAIN_METADATA_PATCH_SHA256}\",\n"
  "  \"restrictedSwiftPatchSHA256\": \"${TOOLCHAIN_RESTRICTED_SWIFT_PATCH_SHA256}\",\n"
  "  \"restrictedLLVMPatchSHA256\": \"${TOOLCHAIN_RESTRICTED_LLVM_PATCH_SHA256}\",\n"
  "  \"webAssemblyStackifyPatchSHA256\": \"${TOOLCHAIN_STACKIFY_PATCH_SHA256}\",\n"
  "  \"tupleArgumentLabelsPatchSHA256\": \"${TOOLCHAIN_TUPLE_LABELS_PATCH_SHA256}\",\n"
  "  \"existentialMetatypeConformancesPatchSHA256\": \"${TOOLCHAIN_METATYPE_CONFORMANCES_PATCH_SHA256}\",\n"
  "  \"noncopyableTypeCastsPatchSHA256\": \"${TOOLCHAIN_NONCOPYABLE_CASTS_PATCH_SHA256}\",\n"
  "  \"noncopyableForcedCastsPatchSHA256\": \"${TOOLCHAIN_NONCOPYABLE_FORCED_CASTS_PATCH_SHA256}\",\n"
  "  \"inlinedCallFilesPatchSHA256\": \"${TOOLCHAIN_INLINED_CALLS_PATCH_SHA256}\",\n"
  "  \"objectiveCAsyncThunksPatchSHA256\": \"${TOOLCHAIN_ASYNC_THUNKS_PATCH_SHA256}\",\n"
  "  \"resultBuilderClosureErrorsPatchSHA256\": \"${TOOLCHAIN_BUILDER_ERRORS_PATCH_SHA256}\",\n"
  "  \"indirectGuaranteedArgumentsPatchSHA256\": \"${TOOLCHAIN_INDIRECT_ARGUMENTS_PATCH_SHA256}\",\n"
  "  \"objectiveCGenericCastsPatchSHA256\": \"${TOOLCHAIN_GENERIC_CASTS_PATCH_SHA256}\",\n"
  "  \"referenceStorageComparisonPatchSHA256\": \"${TOOLCHAIN_STORAGE_COMPARISON_PATCH_SHA256}\",\n"
  "  \"completionResultsPatchSHA256\": \"${TOOLCHAIN_COMPLETION_RESULTS_PATCH_SHA256}\",\n"
  "  \"missingMemberErrorsPatchSHA256\": \"${TOOLCHAIN_MISSING_MEMBERS_PATCH_SHA256}\",\n"
  "  \"typeSizeLimitsPatchSHA256\": \"${TOOLCHAIN_TYPE_SIZES_PATCH_SHA256}\",\n"
  "  \"typeSizeLimitOptionPatchSHA256\": \"${TOOLCHAIN_TYPE_SIZE_OPTION_PATCH_SHA256}\",\n"
  "  \"alwaysWarnDeprecatedPatchSHA256\": \"${TOOLCHAIN_ALWAYS_WARN_PATCH_SHA256}\",\n"
  "  \"bundledMacroPatchSHA256\": \"${bundled_macro_patch}\",\n"
  "  \"macroPatchSHA256\": \"${macro_patch_checksum}\",\n"
  "  \"predicateStringComparisonsPatchSHA256\": \"${predicate_patch_checksum}\",\n"
  "  \"foundationMacroTargetPatchSHA256\": \"${foundation_target_patch_checksum}\",\n"
  "  \"observationSourcePathsPatchSHA256\": \"${observation_patch_checksum}\",\n"
  "  \"producerRevision\": \"${producer_revision}\",\n"
  "  \"producerHasUncommittedChanges\": ${producer_dirty},\n"
  "  \"noticesSHA256\": \"${notices_checksum}\",\n"
  "  \"macroAdapterSHA256\": \"${adapter_checksum}\",\n"
  "  \"nativeCompiler\": \"${device_compiler}\",\n"
  "  \"guestBuiltins\": ${guest_builtins_record},\n"
  "  \"guestFoundation\": ${guest_foundation_record},\n"
  "  \"librarySymbols\": ${symbols_record},\n"
  "  \"macroBuildSupport\": ${macro_sdk_record},\n  \"inputs\": ${TOOLCHAIN_INPUTS},\n  \"artifacts\": ${artifacts}\n}\n")
file(WRITE "${TOOLCHAIN_ARTIFACT_OUTPUT}/Package.swift"
  "// swift-tools-version: 6.3\nimport PackageDescription\n\n"
  "let package = Package(name: \"SwiftCompilerArtifacts\", platforms: [.iOS(.v18)],\n"
  "    products: [.library(name: \"SwiftCompilerArtifacts\", targets: [${product_targets}])],\n"
  "    targets: [\n${package_targets}    ])\n")
message(STATUS "Prepared ${index} checksum-addressed consumer archives.")
