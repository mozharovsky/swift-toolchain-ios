# Read the UUID that connects a thin Mach-O library with its symbols.
function(toolchain_library_uuid output binary)
  execute_process(COMMAND xcrun dwarfdump --uuid "${binary}" OUTPUT_VARIABLE text
    COMMAND_ERROR_IS_FATAL ANY)
  if(NOT text MATCHES "UUID: ([0-9A-F-]+) \\([a-z0-9_]+\\)")
    message(FATAL_ERROR "The library ${binary} has no UUID.")
  endif()
  set(${output} "${CMAKE_MATCH_1}" PARENT_SCOPE)
endfunction()

# Read the names that the dynamic loader binds, without the path of the library. The loader does not
# read the symbol table, so stripping may remove an exported name from that table only.
function(toolchain_loader_symbols output binary)
  execute_process(COMMAND xcrun dyld_info -exports -imports "${binary}" OUTPUT_VARIABLE text
    COMMAND_ERROR_IS_FATAL ANY)
  string(REPLACE "${binary}" "" text "${text}")
  if(NOT text MATCHES "-exports:" OR NOT text MATCHES "-imports:")
    message(FATAL_ERROR "The exports and imports of ${binary} cannot be read.")
  endif()
  set(${output} "${text}" PARENT_SCOPE)
endfunction()

# Copy the symbol table of a library into a dSYM. The libraries are built without debug information,
# so dsymutil warns, and the dSYM gives the names of functions but no lines.
function(toolchain_copy_native_symbols binary symbols)
  execute_process(COMMAND xcrun dsymutil -o "${symbols}" "${binary}" ERROR_QUIET
    COMMAND_ERROR_IS_FATAL ANY)
  # These files name the path of the library on the build machine. Only dsymutil reads them.
  file(REMOVE_RECURSE "${symbols}/Contents/Resources/Relocations")
endfunction()

# Remove the symbols that the dynamic loader does not need from a staged thin Mach-O library.
# Replacement requires unchanged exports, imports, and UUID, and a size that does not increase.
function(toolchain_strip_native_symbols binary)
  set(stripped "${binary}.stripped")
  if(EXISTS "${stripped}")
    message(FATAL_ERROR "The symbol-stripping output already exists. Use a fresh staging directory.")
  endif()
  toolchain_loader_symbols(symbols_before "${binary}")
  toolchain_library_uuid(uuid_before "${binary}")
  execute_process(COMMAND xcrun strip -rSTx -o "${stripped}" "${binary}"
    COMMAND_ERROR_IS_FATAL ANY)
  toolchain_loader_symbols(symbols_after "${stripped}")
  toolchain_library_uuid(uuid_after "${stripped}")
  if(NOT symbols_before STREQUAL symbols_after)
    message(FATAL_ERROR "Stripping changed the symbols that ${binary} exports or imports.")
  endif()
  if(NOT uuid_before STREQUAL uuid_after)
    message(FATAL_ERROR "Stripping changed the UUID of ${binary}.")
  endif()
  file(SIZE "${binary}" bytes_before)
  file(SIZE "${stripped}" bytes_after)
  if(bytes_after GREATER bytes_before)
    message(FATAL_ERROR "Stripping increased a framework's size. Inspect the staged copies.")
  endif()
  file(RENAME "${stripped}" "${binary}")
endfunction()
