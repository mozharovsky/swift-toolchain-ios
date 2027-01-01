include("${CMAKE_CURRENT_LIST_DIR}/CacheManifest.cmake")
toolchain_native_identity(identity)
toolchain_native_files(files "${TOOLCHAIN_SWIFT_BUILD}")
toolchain_record_cache("${TOOLCHAIN_SWIFT_BUILD}/NativeArtifacts.json"
  "${TOOLCHAIN_SWIFT_BUILD}" "${identity}" ${files})
file(READ "${TOOLCHAIN_SWIFT_BUILD}/NativeArtifacts.json" manifest)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Toolchain.lock.json" configuration_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/DisableImmediateExecution.patch" patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/AppleFileSystemMetadata.patch" metadata_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/RestrictedSwiftNativeProfile.patch"
  restricted_swift_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/RestrictedLLVMNativeProfile.patch"
  restricted_llvm_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TupleArgumentLabels.patch"
  tuple_labels_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ExistentialMetatypeConformances.patch"
  metatype_conformances_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/NoncopyableTypeCasts.patch"
  noncopyable_casts_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/NoncopyableForcedCasts.patch"
  noncopyable_forced_casts_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/InlinedCallFiles.patch"
  inlined_calls_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ObjectiveCAsyncThunks.patch"
  async_thunks_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ResultBuilderClosureErrors.patch"
  builder_errors_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/IndirectGuaranteedArguments.patch"
  indirect_arguments_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ObjectiveCGenericCasts.patch"
  generic_casts_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ReferenceStorageComparison.patch"
  storage_comparison_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/CompletionResults.patch"
  completion_results_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/MissingMemberErrors.patch"
  missing_members_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TypeSizeLimits.patch" type_sizes_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TypeSizeLimitOption.patch"
  type_size_option_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/AlwaysWarnDeprecated.patch"
  always_warn_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ConstantRangeWarnings.patch"
  constant_ranges_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TernaryFunctionErrors.patch"
  ternary_functions_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/NumberConversionErrors.patch"
  number_conversions_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/StackArgumentSizes.patch"
  stack_arguments_patch_hash)
file(SHA256 "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/StackObjects.patch" stack_objects_patch_hash)
string(JSON manifest SET "${manifest}" configurationSHA256 "\"${configuration_hash}\"")
string(JSON manifest SET "${manifest}" frontendPatchSHA256 "\"${patch_hash}\"")
string(JSON manifest SET "${manifest}" filesystemMetadataPatchSHA256 "\"${metadata_patch_hash}\"")
string(JSON manifest SET "${manifest}" restrictedSwiftPatchSHA256 "\"${restricted_swift_patch_hash}\"")
string(JSON manifest SET "${manifest}" restrictedLLVMPatchSHA256 "\"${restricted_llvm_patch_hash}\"")
string(JSON manifest SET "${manifest}" tupleArgumentLabelsPatchSHA256
  "\"${tuple_labels_patch_hash}\"")
string(JSON manifest SET "${manifest}" existentialMetatypeConformancesPatchSHA256
  "\"${metatype_conformances_patch_hash}\"")
string(JSON manifest SET "${manifest}" noncopyableTypeCastsPatchSHA256
  "\"${noncopyable_casts_patch_hash}\"")
string(JSON manifest SET "${manifest}" noncopyableForcedCastsPatchSHA256
  "\"${noncopyable_forced_casts_patch_hash}\"")
string(JSON manifest SET "${manifest}" inlinedCallFilesPatchSHA256
  "\"${inlined_calls_patch_hash}\"")
string(JSON manifest SET "${manifest}" objectiveCAsyncThunksPatchSHA256
  "\"${async_thunks_patch_hash}\"")
string(JSON manifest SET "${manifest}" resultBuilderClosureErrorsPatchSHA256
  "\"${builder_errors_patch_hash}\"")
string(JSON manifest SET "${manifest}" indirectGuaranteedArgumentsPatchSHA256
  "\"${indirect_arguments_patch_hash}\"")
string(JSON manifest SET "${manifest}" objectiveCGenericCastsPatchSHA256
  "\"${generic_casts_patch_hash}\"")
string(JSON manifest SET "${manifest}" referenceStorageComparisonPatchSHA256
  "\"${storage_comparison_patch_hash}\"")
string(JSON manifest SET "${manifest}" completionResultsPatchSHA256
  "\"${completion_results_patch_hash}\"")
string(JSON manifest SET "${manifest}" missingMemberErrorsPatchSHA256
  "\"${missing_members_patch_hash}\"")
string(JSON manifest SET "${manifest}" typeSizeLimitsPatchSHA256 "\"${type_sizes_patch_hash}\"")
string(JSON manifest SET "${manifest}" typeSizeLimitOptionPatchSHA256
  "\"${type_size_option_patch_hash}\"")
string(JSON manifest SET "${manifest}" alwaysWarnDeprecatedPatchSHA256
  "\"${always_warn_patch_hash}\"")
string(JSON manifest SET "${manifest}" constantRangeWarningsPatchSHA256
  "\"${constant_ranges_patch_hash}\"")
string(JSON manifest SET "${manifest}" ternaryFunctionErrorsPatchSHA256
  "\"${ternary_functions_patch_hash}\"")
string(JSON manifest SET "${manifest}" numberConversionErrorsPatchSHA256
  "\"${number_conversions_patch_hash}\"")
string(JSON manifest SET "${manifest}" stackArgumentSizesPatchSHA256
  "\"${stack_arguments_patch_hash}\"")
string(JSON manifest SET "${manifest}" stackObjectsPatchSHA256 "\"${stack_objects_patch_hash}\"")
# The receipt names the compiler that built the bridge stage, which the artifact manifest repeats.
if(NOT TOOLCHAIN_NATIVE_COMPILER MATCHES "^AppleClang [0-9]+(\\.[0-9]+)*$")
  message(FATAL_ERROR "The native libraries must be built with the selected Xcode's clang.")
endif()
string(JSON manifest SET "${manifest}" nativeCompiler "\"${TOOLCHAIN_NATIVE_COMPILER}\"")
file(WRITE "${TOOLCHAIN_SWIFT_BUILD}/NativeArtifacts.json.tmp" "${manifest}\n")
file(RENAME "${TOOLCHAIN_SWIFT_BUILD}/NativeArtifacts.json.tmp"
  "${TOOLCHAIN_SWIFT_BUILD}/NativeArtifacts.json")
