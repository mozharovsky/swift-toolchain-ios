# The check builds a program with the packaged simulator compiler in a booted iOS Simulator. The
# build writes the references of the program into a file. They must be equal to those of an
# annotation of each source file, also if the program has an error.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the reference check.")
  endif()
endforeach()
if(NOT EXISTS "${TOOLCHAIN_TEST_FRAMEWORKS}/SwiftCompilerBridge.framework/SwiftCompilerBridge")
  message(FATAL_ERROR "TOOLCHAIN_TEST_FRAMEWORKS must name the packaged simulator frameworks.")
endif()
if(NOT EXISTS "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift" OR NOT DEFINED TOOLCHAIN_TEST_ROOT)
  message(FATAL_ERROR "Set TOOLCHAIN_BOOTSTRAP_ROOT to the pinned Swift toolchain usr directory.")
endif()
set(TOOLCHAIN_PLATFORM simulator)
include("${TOOLCHAIN_SOURCE_DIR}/CMake/Inputs.cmake")
file(REMOVE_RECURSE "${TOOLCHAIN_TEST_ROOT}")
# The compiler loads macros only from the frameworks folder of the main bundle. The bundle of a tool
# is its directory.
file(COPY "${TOOLCHAIN_TEST_FRAMEWORKS}/" DESTINATION "${TOOLCHAIN_TEST_ROOT}/Frameworks"
  PATTERN SwiftCompilerSDK.framework EXCLUDE)
foreach(tool FrontendTool AnnotationTool)
  execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang
    -target "${TOOLCHAIN_COMPILER_HOST}" -std=c17 -Wall -Wextra -Werror -Wpedantic
    -I "${TOOLCHAIN_SOURCE_DIR}/Sources/CompilerBridge"
    "${TOOLCHAIN_SOURCE_DIR}/Tests/CompilerBridgeTests/${tool}.c"
    -F "${TOOLCHAIN_TEST_ROOT}/Frameworks" -framework SwiftCompilerBridge
    "-Wl,-rpath,@executable_path/Frameworks" -o "${TOOLCHAIN_TEST_ROOT}/${tool}"
    COMMAND_ERROR_IS_FATAL ANY)
endforeach()
execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" --show-sdk-path
  OUTPUT_VARIABLE sdk OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
set(target arm64-apple-ios26.0-simulator)
set(frameworks "${TOOLCHAIN_TEST_ROOT}/Frameworks")
set(options -target ${target} -sdk "${sdk}" -resource-dir "${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift"
  -parse-as-library -swift-version 6 -module-name Fixture
  -module-cache-path "${TOOLCHAIN_TEST_ROOT}/ModuleCache"
  -in-process-plugin-server-path
  "${frameworks}/SwiftInProcPluginServer.framework/SwiftInProcPluginServer"
  -load-resolved-plugin
  "${frameworks}/ObservationMacros.framework/ObservationMacros##ObservationMacros"
  -bridge-check-objc-calls -bridge-objc-selector-prefix=app_)

set(names Names MoreNames KeptNames Delegates)
set(files ${names})
list(TRANSFORM files REPLACE "^(.+)$" "${TOOLCHAIN_SOURCE_DIR}/Tests/ObjectiveCTests/\\1.swift")

# Finds the references of a source file in a document. The order of the files does not matter.
function(find_references output document path)
  string(JSON count LENGTH "${document}" files)
  math(EXPR last "${count} - 1")
  foreach(index RANGE ${last})
    string(JSON candidate GET "${document}" files ${index} path)
    if(candidate STREQUAL path)
      string(JSON references GET "${document}" files ${index} references)
      set(${output} "${references}" PARENT_SCOPE)
      return()
    endif()
  endforeach()
  message(FATAL_ERROR "The build lists no references of ${path}.")
endfunction()

# Fails if a successful build has written no object.
function(require_object name)
  if(NOT EXISTS "${TOOLCHAIN_TEST_ROOT}/${name}.o")
    message(FATAL_ERROR "The build of ${name} succeeded without an object.")
  endif()
endfunction()

# Builds a program and compares the references of its files with annotations. The object must be
# equal to the one of a build without the file. Each remaining argument is a source file.
function(check_references name expected_status)
  set(document_path "${TOOLCHAIN_TEST_ROOT}/${name}.json")
  set(object "${TOOLCHAIN_TEST_ROOT}/${name}.o")
  set(objects "")
  foreach(option "" "-bridge-references-path=${document_path}")
    file(REMOVE "${object}")
    execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}"
      "${TOOLCHAIN_TEST_ROOT}/FrontendTool" -c ${ARGN} ${options} -O ${option} -o "${object}"
      RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
    if(NOT status EQUAL expected_status)
      message(FATAL_ERROR "The build of ${name} ended with ${status} instead of \
${expected_status}. ${diagnostics}")
    endif()
    if(status EQUAL 0)
      require_object("${name}")
    endif()
    if(EXISTS "${object}")
      file(SHA256 "${object}" digest)
      list(APPEND objects "${digest}")
    else()
      list(APPEND objects "no object")
    endif()
  endforeach()
  list(REMOVE_DUPLICATES objects)
  list(LENGTH objects count)
  if(NOT count EQUAL 1)
    message(FATAL_ERROR "The file for the references changes the object of ${name}.")
  endif()
  file(READ "${document_path}" document)
  string(JSON count LENGTH "${document}" files)
  list(LENGTH ARGN expected_count)
  if(NOT count EQUAL expected_count)
    message(FATAL_ERROR "The build of ${name} lists ${count} files instead of ${expected_count}.")
  endif()
  foreach(file IN LISTS ARGN)
    execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}"
      "${TOOLCHAIN_TEST_ROOT}/AnnotationTool" "${file}" -typecheck ${ARGN} ${options}
      RESULT_VARIABLE status OUTPUT_VARIABLE annotation ERROR_VARIABLE error)
    if(NOT status EQUAL 0)
      message(FATAL_ERROR "The packaged compiler could not annotate ${file}. ${error}")
    endif()
    find_references(actual "${document}" "${file}")
    string(JSON expected GET "${annotation}" references)
    string(JSON size LENGTH "${annotation}" references)
    if(size EQUAL 0)
      message(FATAL_ERROR "The annotation of ${file} has no references to compare.")
    endif()
    string(JSON equal EQUAL "${actual}" "${expected}")
    if(NOT equal)
      message(FATAL_ERROR "The build and the annotation of ${file} have other references. \
${actual} ${expected}")
    endif()
  endforeach()
endfunction()

check_references(Program 0 ${files})

# The file has uses that the bridge refuses after the type check.
check_references(Refused 1 "${TOOLCHAIN_SOURCE_DIR}/Tests/ObjectiveCTests/Calls.swift")

# The compiler finds this error itself. References beside the error can be absent, but a build and
# an annotation leave out the same ones.
set(wrong "${TOOLCHAIN_TEST_ROOT}/Wrong.swift")
file(WRITE "${wrong}" "func add(_ value: Int) -> Int { value + 1 }\nlet sum: String = add(2)\n")
check_references(Wrong 1 "${wrong}")

# The compiler type-checks only the function bodies of a primary file.
list(GET files 0 first)
list(SUBLIST files 1 -1 others)
execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}"
  "${TOOLCHAIN_TEST_ROOT}/FrontendTool" -c -primary-file "${first}" ${others} ${options}
  "-bridge-references-path=${TOOLCHAIN_TEST_ROOT}/Primary.json"
  -o "${TOOLCHAIN_TEST_ROOT}/Primary.o"
  RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
if(NOT status EQUAL 0)
  message(FATAL_ERROR "The packaged compiler could not compile ${first}. ${diagnostics}")
endif()
require_object(Primary)
file(READ "${TOOLCHAIN_TEST_ROOT}/Primary.json" primary)
file(READ "${TOOLCHAIN_TEST_ROOT}/Program.json" program)
string(JSON count LENGTH "${primary}" files)
if(NOT count EQUAL 1)
  message(FATAL_ERROR "A build with one primary file lists ${count} files.")
endif()
find_references(actual "${primary}" "${first}")
find_references(expected "${program}" "${first}")
string(JSON equal EQUAL "${actual}" "${expected}")
if(NOT equal)
  message(FATAL_ERROR "A build with a primary file has other references. ${actual} ${expected}")
endif()

# A build must also succeed if the bridge cannot write the file.
execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}"
  "${TOOLCHAIN_TEST_ROOT}/FrontendTool" -c ${files} ${options}
  "-bridge-references-path=${TOOLCHAIN_TEST_ROOT}/missing/References.json"
  -o "${TOOLCHAIN_TEST_ROOT}/Unwritten.o"
  RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
if(NOT status EQUAL 0)
  message(FATAL_ERROR "The build failed because it could not write the references. ${diagnostics}")
endif()
require_object(Unwritten)
message(STATUS "A build writes the references that an annotation of each file returns.")
