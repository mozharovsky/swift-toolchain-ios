include("${TOOLCHAIN_SOURCE_DIR}/CMake/StripNativeSymbols.cmake")
file(MAKE_DIRECTORY "${TOOLCHAIN_TEST_ROOT}")
string(RANDOM LENGTH 12 ALPHABET 0123456789abcdef suffix)
set(binary "${TOOLCHAIN_TEST_ROOT}/fixture-${suffix}.dylib")
file(COPY_FILE "${TOOLCHAIN_TEST_LIBRARY}" "${binary}")
execute_process(COMMAND "${CMAKE_COMMAND}" -E env "TOOLCHAIN_TEST_LIBRARY=${binary}"
  "${TOOLCHAIN_TEST_LOADER}" COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND xcrun nm -a -j "${binary}" OUTPUT_VARIABLE symbols_before
  COMMAND_ERROR_IS_FATAL ANY)
foreach(symbol _toolchain_fixture_total _toolchain_fixture_double)
  if(NOT symbols_before MATCHES "${symbol}([\r\n]|$)")
    message(FATAL_ERROR "The fixture must retain local symbols before stripping. ${symbol}")
  endif()
endforeach()
set(symbols "${TOOLCHAIN_TEST_ROOT}/fixture-${suffix}.dSYM")
toolchain_copy_native_symbols("${binary}" "${symbols}")
toolchain_strip_native_symbols("${binary}")
toolchain_library_uuid(library_uuid "${binary}")
toolchain_library_uuid(symbols_uuid "${symbols}")
if(NOT library_uuid STREQUAL symbols_uuid)
  message(FATAL_ERROR "The symbols must have the UUID of the stripped library.")
endif()
execute_process(COMMAND grep -rlaF "${TOOLCHAIN_TEST_ROOT}" "${symbols}"
  RESULT_VARIABLE status OUTPUT_VARIABLE machine_paths)
if(NOT status EQUAL 1)
  message(FATAL_ERROR "The dSYM names a path of the build machine. ${machine_paths}")
endif()
# A crash report has only addresses. The dSYM must give the name of a function that the library lost.
file(GLOB symbols_file "${symbols}/Contents/Resources/DWARF/*")
execute_process(COMMAND xcrun nm -a "${symbols_file}" OUTPUT_VARIABLE saved_symbols
  COMMAND_ERROR_IS_FATAL ANY)
if(NOT saved_symbols MATCHES "([0-9a-f]+) t _toolchain_fixture_double")
  message(FATAL_ERROR "The dSYM lacks the name of a local function.")
endif()
set(address "0x${CMAKE_MATCH_1}")
# The fixture has the architecture of the build machine, and packaged libraries have arm64.
execute_process(COMMAND xcrun lipo -archs "${symbols_file}" OUTPUT_VARIABLE architecture
  OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND xcrun atos -arch "${architecture}" -o "${symbols_file}" -l 0x0 "${address}"
  OUTPUT_VARIABLE name COMMAND_ERROR_IS_FATAL ANY)
if(NOT name MATCHES "^toolchain_fixture_double ")
  message(FATAL_ERROR "The dSYM does not name the address of a local function. ${name}")
endif()
execute_process(COMMAND xcrun nm -a -j "${binary}" OUTPUT_VARIABLE symbols_after
  COMMAND_ERROR_IS_FATAL ANY)
foreach(symbol _toolchain_fixture_total _toolchain_fixture_double)
  if(symbols_after MATCHES "${symbol}([\r\n]|$)")
    message(FATAL_ERROR "The fixture still contains a removed local symbol. ${symbol}")
  endif()
endforeach()
# Embedding applications sign rewritten Mach-O images before loading them.
execute_process(COMMAND /usr/bin/codesign --force --sign - "${binary}" COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND "${CMAKE_COMMAND}" -E env "TOOLCHAIN_TEST_LIBRARY=${binary}"
  "${TOOLCHAIN_TEST_LOADER}" COMMAND_ERROR_IS_FATAL ANY)
file(REMOVE "${binary}")
file(REMOVE_RECURSE "${symbols}")
