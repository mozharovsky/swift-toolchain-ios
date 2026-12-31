# The export list is the one record of the functions that other libraries can call in the bridge.
set(TOOLCHAIN_BRIDGE_EXPORTS_FILE
  "${CMAKE_CURRENT_LIST_DIR}/../Sources/CompilerBridge/ExportedSymbols.txt")

# Read the symbol names of the list without its comments. The names have the underscore of Mach-O.
function(toolchain_bridge_exports output)
  file(STRINGS "${TOOLCHAIN_BRIDGE_EXPORTS_FILE}" names REGEX "^_[A-Za-z0-9_]+$")
  list(SORT names)
  set(${output} "${names}" PARENT_SCOPE)
endfunction()

# Read the symbol names of the functions that the text of a C header declares.
function(toolchain_header_functions output text)
  # Comments name functions too.
  string(REGEX REPLACE "//[^\n]*" "" text "${text}")
  string(REGEX MATCHALL "swift_(compiler|toolchain)_[a-z0-9_]+\\(" calls "${text}")
  set(names "")
  foreach(call IN LISTS calls)
    string(REPLACE "(" "" name "${call}")
    list(APPEND names "_${name}")
  endforeach()
  list(REMOVE_DUPLICATES names)
  list(SORT names)
  set(${output} "${names}" PARENT_SCOPE)
endfunction()

# Stop if the bridge exports a function that the list lacks, or lacks a function of the list.
function(toolchain_verify_bridge_exports binary)
  execute_process(COMMAND xcrun nm -g -U -j "${binary}" OUTPUT_VARIABLE exports
    OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
  string(REPLACE "\n" ";" exports "${exports}")
  list(SORT exports)
  toolchain_bridge_exports(expected)
  if(NOT exports STREQUAL expected)
    list(LENGTH exports count)
    set(missing ${expected})
    list(REMOVE_ITEM missing ${exports})
    set(extra ${exports})
    list(REMOVE_ITEM extra ${expected})
    list(SUBLIST extra 0 5 extra)
    list(JOIN missing ", " missing)
    list(JOIN extra ", " extra)
    message(FATAL_ERROR "The compiler bridge exports ${count} symbols, which differ from "
      "ExportedSymbols.txt. Missing: ${missing}. First unlisted: ${extra}.")
  endif()
endfunction()
