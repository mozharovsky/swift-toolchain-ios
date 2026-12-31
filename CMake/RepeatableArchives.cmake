find_program(TOOLCHAIN_ARCHIVE_TOOL NAMES ditto PATHS /usr/bin NO_DEFAULT_PATH REQUIRED)

# Xcode lists the two slices of an XCFramework in a different order from run to run.
function(toolchain_sort_xcframework directory)
  set(metadata "${directory}/Info.plist")
  execute_process(COMMAND plutil -extract AvailableLibraries.0.LibraryIdentifier raw -o - "${metadata}"
    OUTPUT_VARIABLE first OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
  if(first STREQUAL "ios-arm64")
    return()
  endif()
  execute_process(COMMAND plutil -extract AvailableLibraries.0 json -o - "${metadata}"
    OUTPUT_VARIABLE slice OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
  execute_process(COMMAND plutil -remove AvailableLibraries.0 "${metadata}"
    COMMAND_ERROR_IS_FATAL ANY)
  execute_process(COMMAND plutil -insert AvailableLibraries.1 -json "${slice}" "${metadata}"
    COMMAND_ERROR_IS_FATAL ANY)
endfunction()

# An archive stores the modes of its files. With a strict umask, other users could not read them.
# Equal files give equal archives only if the files also have the same times. An archive stores file
# times in local time, so both commands run in UTC. The time has the form that touch -t reads.
function(toolchain_write_archive directory archive time)
  execute_process(COMMAND chmod -R u=rwX,go=rX "${directory}" COMMAND_ERROR_IS_FATAL ANY)
  execute_process(COMMAND "${CMAKE_COMMAND}" -E env TZ=UTC
    find "${directory}" -exec touch -h -t "${time}" "{}" + COMMAND_ERROR_IS_FATAL ANY)
  execute_process(COMMAND "${CMAKE_COMMAND}" -E env TZ=UTC
    "${TOOLCHAIN_ARCHIVE_TOOL}" -c -k --keepParent --norsrc "${directory}" "${archive}"
    COMMAND_ERROR_IS_FATAL ANY)
endfunction()
