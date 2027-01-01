if(NOT DEFINED TOOLCHAIN_NATIVE_CACHE OR NOT IS_DIRECTORY "${TOOLCHAIN_NATIVE_CACHE}")
  message(FATAL_ERROR "Set TOOLCHAIN_NATIVE_CACHE to a prepared native producer cache.")
endif()
file(REAL_PATH "${TOOLCHAIN_NATIVE_CACHE}" TOOLCHAIN_NATIVE_CACHE)
set(TOOLCHAIN_SOURCE_ROOT "${TOOLCHAIN_NATIVE_CACHE}/sources")
include("${CMAKE_CURRENT_LIST_DIR}/Inputs.cmake")
file(SHA256 "${TOOLCHAIN_LOCK_FILE}" lock_digest)
toolchain_native_compiler_identity(TOOLCHAIN_NATIVE_COMPILER_IDENTITY)
string(SHA256 input_digest
  "${lock_digest}${TOOLCHAIN_PATCH_SHA256}${TOOLCHAIN_METADATA_PATCH_SHA256}${TOOLCHAIN_RESTRICTED_SWIFT_PATCH_SHA256}${TOOLCHAIN_RESTRICTED_LLVM_PATCH_SHA256}${TOOLCHAIN_TUPLE_LABELS_PATCH_SHA256}${TOOLCHAIN_METATYPE_CONFORMANCES_PATCH_SHA256}${TOOLCHAIN_NONCOPYABLE_CASTS_PATCH_SHA256}${TOOLCHAIN_NONCOPYABLE_FORCED_CASTS_PATCH_SHA256}${TOOLCHAIN_INLINED_CALLS_PATCH_SHA256}${TOOLCHAIN_ASYNC_THUNKS_PATCH_SHA256}${TOOLCHAIN_BUILDER_ERRORS_PATCH_SHA256}${TOOLCHAIN_INDIRECT_ARGUMENTS_PATCH_SHA256}${TOOLCHAIN_GENERIC_CASTS_PATCH_SHA256}${TOOLCHAIN_STORAGE_COMPARISON_PATCH_SHA256}${TOOLCHAIN_COMPLETION_RESULTS_PATCH_SHA256}${TOOLCHAIN_MISSING_MEMBERS_PATCH_SHA256}${TOOLCHAIN_TYPE_SIZES_PATCH_SHA256}${TOOLCHAIN_TYPE_SIZE_OPTION_PATCH_SHA256}${TOOLCHAIN_ALWAYS_WARN_PATCH_SHA256}${TOOLCHAIN_CONSTANT_RANGES_PATCH_SHA256}${TOOLCHAIN_TERNARY_FUNCTIONS_PATCH_SHA256}${TOOLCHAIN_NUMBER_CONVERSIONS_PATCH_SHA256}${TOOLCHAIN_STACK_ARGUMENTS_PATCH_SHA256}${TOOLCHAIN_STACK_OBJECTS_PATCH_SHA256}${TOOLCHAIN_NATIVE_COMPILER_IDENTITY}")
set(TOOLCHAIN_BUILD_ROOT "${TOOLCHAIN_NATIVE_CACHE}/build/${input_digest}")
string(APPEND TOOLCHAIN_BUILD_ROOT "/${TOOLCHAIN_PLATFORM}")
set(TOOLCHAIN_SWIFT_BUILD "${TOOLCHAIN_BUILD_ROOT}/swift-ios")
set(TOOLCHAIN_COMPILER_LIBRARIES "${TOOLCHAIN_SWIFT_BUILD}/lib/swift/host/compiler")
if(NOT EXISTS "${TOOLCHAIN_SWIFT_BUILD}/lib/libSwiftCompilerBridge.dylib")
  message(FATAL_ERROR "Build toolchain-compiler before preparing consumer artifacts.")
endif()
include("${CMAKE_CURRENT_LIST_DIR}/CacheManifest.cmake")
toolchain_native_identity(native_identity)
toolchain_native_files(native_files "${TOOLCHAIN_SWIFT_BUILD}")
toolchain_verify_cache("${TOOLCHAIN_SWIFT_BUILD}/NativeArtifacts.json"
  "${TOOLCHAIN_SWIFT_BUILD}" "${native_identity}" ${native_files})
file(SHA256 "${TOOLCHAIN_SWIFT_BUILD}/NativeArtifacts.json" TOOLCHAIN_NATIVE_RECEIPT_SHA256)
file(READ "${TOOLCHAIN_SWIFT_BUILD}/NativeArtifacts.json" native_manifest)
string(JSON recorded_lock GET "${native_manifest}" configurationSHA256)
string(JSON recorded_patch GET "${native_manifest}" frontendPatchSHA256)
string(JSON recorded_metadata_patch GET "${native_manifest}" filesystemMetadataPatchSHA256)
string(JSON recorded_restricted_swift_patch GET "${native_manifest}" restrictedSwiftPatchSHA256)
string(JSON recorded_restricted_llvm_patch GET "${native_manifest}" restrictedLLVMPatchSHA256)
string(JSON recorded_tuple_labels_patch GET "${native_manifest}" tupleArgumentLabelsPatchSHA256)
string(JSON recorded_metatype_conformances_patch GET "${native_manifest}"
  existentialMetatypeConformancesPatchSHA256)
string(JSON recorded_noncopyable_casts_patch GET "${native_manifest}"
  noncopyableTypeCastsPatchSHA256)
string(JSON recorded_noncopyable_forced_casts_patch GET "${native_manifest}"
  noncopyableForcedCastsPatchSHA256)
string(JSON recorded_inlined_calls_patch GET "${native_manifest}" inlinedCallFilesPatchSHA256)
string(JSON recorded_async_thunks_patch GET "${native_manifest}" objectiveCAsyncThunksPatchSHA256)
string(JSON recorded_builder_errors_patch GET "${native_manifest}"
  resultBuilderClosureErrorsPatchSHA256)
string(JSON recorded_indirect_arguments_patch GET "${native_manifest}"
  indirectGuaranteedArgumentsPatchSHA256)
string(JSON recorded_generic_casts_patch GET "${native_manifest}" objectiveCGenericCastsPatchSHA256)
string(JSON recorded_storage_comparison_patch GET "${native_manifest}"
  referenceStorageComparisonPatchSHA256)
string(JSON recorded_completion_results_patch GET "${native_manifest}"
  completionResultsPatchSHA256)
string(JSON recorded_missing_members_patch GET "${native_manifest}"
  missingMemberErrorsPatchSHA256)
string(JSON recorded_type_sizes_patch GET "${native_manifest}" typeSizeLimitsPatchSHA256)
string(JSON recorded_type_size_option_patch GET "${native_manifest}" typeSizeLimitOptionPatchSHA256)
string(JSON recorded_always_warn_patch GET "${native_manifest}" alwaysWarnDeprecatedPatchSHA256)
string(JSON recorded_constant_ranges_patch GET "${native_manifest}"
  constantRangeWarningsPatchSHA256)
string(JSON recorded_ternary_functions_patch GET "${native_manifest}"
  ternaryFunctionErrorsPatchSHA256)
string(JSON recorded_number_conversions_patch GET "${native_manifest}"
  numberConversionErrorsPatchSHA256)
string(JSON recorded_stack_arguments_patch GET "${native_manifest}"
  stackArgumentSizesPatchSHA256)
string(JSON recorded_stack_objects_patch GET "${native_manifest}" stackObjectsPatchSHA256)
string(JSON TOOLCHAIN_NATIVE_COMPILER GET "${native_manifest}" nativeCompiler)
if(NOT recorded_lock STREQUAL lock_digest OR NOT recorded_patch STREQUAL TOOLCHAIN_PATCH_SHA256
    OR NOT recorded_metadata_patch STREQUAL TOOLCHAIN_METADATA_PATCH_SHA256
    OR NOT recorded_restricted_swift_patch STREQUAL TOOLCHAIN_RESTRICTED_SWIFT_PATCH_SHA256
    OR NOT recorded_restricted_llvm_patch STREQUAL TOOLCHAIN_RESTRICTED_LLVM_PATCH_SHA256
    OR NOT recorded_tuple_labels_patch STREQUAL TOOLCHAIN_TUPLE_LABELS_PATCH_SHA256
    OR NOT recorded_metatype_conformances_patch STREQUAL
      TOOLCHAIN_METATYPE_CONFORMANCES_PATCH_SHA256
    OR NOT recorded_noncopyable_casts_patch STREQUAL TOOLCHAIN_NONCOPYABLE_CASTS_PATCH_SHA256
    OR NOT recorded_noncopyable_forced_casts_patch STREQUAL
      TOOLCHAIN_NONCOPYABLE_FORCED_CASTS_PATCH_SHA256
    OR NOT recorded_inlined_calls_patch STREQUAL TOOLCHAIN_INLINED_CALLS_PATCH_SHA256
    OR NOT recorded_async_thunks_patch STREQUAL TOOLCHAIN_ASYNC_THUNKS_PATCH_SHA256
    OR NOT recorded_builder_errors_patch STREQUAL TOOLCHAIN_BUILDER_ERRORS_PATCH_SHA256
    OR NOT recorded_indirect_arguments_patch STREQUAL TOOLCHAIN_INDIRECT_ARGUMENTS_PATCH_SHA256
    OR NOT recorded_generic_casts_patch STREQUAL TOOLCHAIN_GENERIC_CASTS_PATCH_SHA256
    OR NOT recorded_storage_comparison_patch STREQUAL TOOLCHAIN_STORAGE_COMPARISON_PATCH_SHA256
    OR NOT recorded_completion_results_patch STREQUAL TOOLCHAIN_COMPLETION_RESULTS_PATCH_SHA256
    OR NOT recorded_missing_members_patch STREQUAL TOOLCHAIN_MISSING_MEMBERS_PATCH_SHA256
    OR NOT recorded_type_sizes_patch STREQUAL TOOLCHAIN_TYPE_SIZES_PATCH_SHA256
    OR NOT recorded_type_size_option_patch STREQUAL TOOLCHAIN_TYPE_SIZE_OPTION_PATCH_SHA256
    OR NOT recorded_always_warn_patch STREQUAL TOOLCHAIN_ALWAYS_WARN_PATCH_SHA256
    OR NOT recorded_constant_ranges_patch STREQUAL TOOLCHAIN_CONSTANT_RANGES_PATCH_SHA256
    OR NOT recorded_ternary_functions_patch STREQUAL TOOLCHAIN_TERNARY_FUNCTIONS_PATCH_SHA256
    OR NOT recorded_number_conversions_patch STREQUAL TOOLCHAIN_NUMBER_CONVERSIONS_PATCH_SHA256
    OR NOT recorded_stack_arguments_patch STREQUAL TOOLCHAIN_STACK_ARGUMENTS_PATCH_SHA256
    OR NOT recorded_stack_objects_patch STREQUAL TOOLCHAIN_STACK_OBJECTS_PATCH_SHA256)
  message(FATAL_ERROR "The native cache provenance does not match the selected lock and patch.")
endif()
