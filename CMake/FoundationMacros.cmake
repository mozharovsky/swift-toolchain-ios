# The patches of the copied macro sources. Each one applies to the result of the patches before it.
set(TOOLCHAIN_FOUNDATION_MACRO_PATCHES PredicateStringComparisons FoundationMacroTarget)

# swift-foundation builds its macros in the Swift 5 language mode with these upcoming features, so
# its upstream warnings stay warnings. The library definition omits the executable entry point, as
# in the plugin that Swift's Linux toolchains install.
set(TOOLCHAIN_FOUNDATION_MACRO_LANGUAGE -swift-version 5 -D FOUNDATION_MACROS_LIBRARY
  -enable-experimental-feature AccessLevelOnImport -enable-experimental-feature StrictConcurrency
  -enable-upcoming-feature InferSendableFromCaptures
  -enable-upcoming-feature MemberImportVisibility)

# Macro preparation and packaging expect the same copied upstream files in the macro receipt.
function(toolchain_foundation_macro_sources output)
  file(GLOB inputs "${TOOLCHAIN_FOUNDATION_SOURCE}/Sources/FoundationMacros/*.swift")
  list(SORT inputs)
  set(sources "")
  foreach(input IN LISTS inputs)
    get_filename_component(filename "${input}" NAME)
    list(APPEND sources "Source/FoundationMacros/${filename}")
  endforeach()
  if(NOT sources)
    message(FATAL_ERROR "The swift-foundation source contains no Foundation macro sources.")
  endif()
  set(${output} "${sources}" PARENT_SCOPE)
endfunction()

# Copies the macro sources into an output directory and patches the copies.
function(toolchain_copy_foundation_macros output)
  foreach(source IN LISTS ARGN)
    get_filename_component(filename "${source}" NAME)
    configure_file("${TOOLCHAIN_FOUNDATION_SOURCE}/Sources/FoundationMacros/${filename}"
      "${output}/${source}" COPYONLY)
  endforeach()
  foreach(patch IN LISTS TOOLCHAIN_FOUNDATION_MACRO_PATCHES)
    execute_process(COMMAND patch -p1 --forward --fuzz=0 --input
      "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/../Patches/${patch}.patch"
      WORKING_DIRECTORY "${output}/Source/FoundationMacros" COMMAND_ERROR_IS_FATAL ANY)
  endforeach()
endfunction()

# Joins the digests of the patches for the macro cache identity.
function(toolchain_foundation_macro_patch_digests output)
  set(digests "")
  foreach(patch IN LISTS TOOLCHAIN_FOUNDATION_MACRO_PATCHES)
    file(SHA256 "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/../Patches/${patch}.patch" digest)
    string(APPEND digests "${digest}")
  endforeach()
  set(${output} "${digests}" PARENT_SCOPE)
endfunction()
