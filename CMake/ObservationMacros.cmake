set(TOOLCHAIN_OBSERVATION_MACRO_PATCH
  "${CMAKE_CURRENT_LIST_DIR}/../Patches/ObservationSourcePaths.patch")

# Copies the Observation macro sources into an output directory and patches the copies. The compiler
# build reads the original files, so they stay unchanged.
function(toolchain_copy_observation_macros output result)
  file(GLOB inputs "${TOOLCHAIN_SWIFT_SOURCE}/lib/Macros/Sources/ObservationMacros/*.swift")
  if(NOT inputs)
    message(FATAL_ERROR "The Swift source contains no Observation macro sources.")
  endif()
  set(sources "")
  foreach(input IN LISTS inputs)
    get_filename_component(filename "${input}" NAME)
    set(source "${output}/Source/ObservationMacros/${filename}")
    configure_file("${input}" "${source}" COPYONLY)
    list(APPEND sources "${source}")
  endforeach()
  execute_process(COMMAND patch -p1 --forward --fuzz=0 --input "${TOOLCHAIN_OBSERVATION_MACRO_PATCH}"
    WORKING_DIRECTORY "${output}/Source/ObservationMacros" COMMAND_ERROR_IS_FATAL ANY)
  set(${result} "${sources}" PARENT_SCOPE)
endfunction()
