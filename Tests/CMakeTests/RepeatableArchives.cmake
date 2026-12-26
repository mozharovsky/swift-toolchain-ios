include("${TOOLCHAIN_SOURCE_DIR}/CMake/RepeatableArchives.cmake")
file(REMOVE_RECURSE "${TOOLCHAIN_TEST_ROOT}")

# Write the same framework with its slices and file times in the given order.
function(write_fixture directory zone written first second)
  set(slices "")
  foreach(slice "${first}" "${second}")
    file(WRITE "${directory}/${slice}/Fixture.framework/Fixture" "${slice}")
    string(APPEND slices "<dict><key>LibraryIdentifier</key><string>${slice}</string></dict>\n")
  endforeach()
  file(WRITE "${directory}/Info.plist" "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
    "<plist version=\"1.0\"><dict><key>AvailableLibraries</key><array>\n${slices}</array></dict></plist>\n")
  execute_process(COMMAND plutil -convert xml1 "${directory}/Info.plist" COMMAND_ERROR_IS_FATAL ANY)
  execute_process(COMMAND find "${directory}" -exec touch -t "${written}" "{}" +
    COMMAND_ERROR_IS_FATAL ANY)
  set(ENV{TZ} "${zone}")
  toolchain_sort_xcframework("${directory}")
  toolchain_write_archive("${directory}" "${directory}.zip" 202612261210.12)
endfunction()

set(first "${TOOLCHAIN_TEST_ROOT}/first/Fixture.xcframework")
set(second "${TOOLCHAIN_TEST_ROOT}/second/Fixture.xcframework")
write_fixture("${first}" UTC 202601010000.00 ios-arm64 ios-arm64-simulator)
write_fixture("${second}" Asia/Tokyo 202602020000.00 ios-arm64-simulator ios-arm64)
file(SHA256 "${first}.zip" first_checksum)
file(SHA256 "${second}.zip" second_checksum)
if(NOT first_checksum STREQUAL second_checksum)
  message(FATAL_ERROR "The same framework must give the same archive in every run.")
endif()
execute_process(COMMAND plutil -extract AvailableLibraries.1.LibraryIdentifier raw -o - "${second}/Info.plist"
  OUTPUT_VARIABLE last OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
if(NOT last STREQUAL "ios-arm64-simulator")
  message(FATAL_ERROR "Sorting must keep both slices of the framework.")
endif()
