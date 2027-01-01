cmake_minimum_required(VERSION 3.27)
project(ToolchainSourcePreparation NONE)
include(ExternalProject)

# ExternalProject owns extraction and successful patch stamps in one graph shared by all plans.
set(patch_command "")
if(TOOLCHAIN_SOURCE_NAME STREQUAL "swift")
  set(patch_command "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/DisableImmediateExecution.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/RestrictedSwiftNativeProfile.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TupleArgumentLabels.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ExistentialMetatypeConformances.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/NoncopyableTypeCasts.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/NoncopyableForcedCasts.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/InlinedCallFiles.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ObjectiveCAsyncThunks.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ResultBuilderClosureErrors.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/IndirectGuaranteedArguments.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ObjectiveCGenericCasts.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ReferenceStorageComparison.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/CompletionResults.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/MissingMemberErrors.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TypeSizeLimits.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TypeSizeLimitOption.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/AlwaysWarnDeprecated.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/ConstantRangeWarnings.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/TernaryFunctionErrors.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/NumberConversionErrors.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/StackObjects.patch")
elseif(TOOLCHAIN_SOURCE_NAME STREQUAL "llvm-project")
  set(patch_command "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/AppleFileSystemMetadata.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/RestrictedLLVMNativeProfile.patch"
    COMMAND "${TOOLCHAIN_PATCH}" -p1 --forward --fuzz=0 --input
    "${TOOLCHAIN_REPOSITORY_ROOT}/Patches/StackArgumentSizes.patch")
endif()
ExternalProject_Add(prepare-source
  SOURCE_DIR "${TOOLCHAIN_SOURCE_DIRECTORY}"
  DOWNLOAD_DIR "${TOOLCHAIN_DOWNLOAD_DIRECTORY}"
  DOWNLOAD_NAME "${TOOLCHAIN_SOURCE_NAME}-${TOOLCHAIN_SOURCE_REVISION}.tar.gz"
  URL "${TOOLCHAIN_SOURCE_URL}"
  URL_HASH "SHA256=${TOOLCHAIN_SOURCE_SHA256}"
  DOWNLOAD_EXTRACT_TIMESTAMP FALSE
  TLS_VERIFY TRUE
  TIMEOUT 300
  INACTIVITY_TIMEOUT 30
  UPDATE_COMMAND ""
  PATCH_COMMAND ${patch_command}
  CONFIGURE_COMMAND ""
  BUILD_COMMAND ""
  INSTALL_COMMAND "")
