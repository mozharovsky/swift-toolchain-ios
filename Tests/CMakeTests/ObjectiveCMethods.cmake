# The check runs the packaged simulator compiler in a booted iOS Simulator with the options for
# Objective-C methods. The compiler and the annotation must report an error at each line of a fixture
# that ends with an error mark, and nowhere else. A program with new selectors must link and run.
foreach(input TOOLCHAIN_TEST_FRAMEWORKS TOOLCHAIN_TEST_SIMULATOR TOOLCHAIN_BOOTSTRAP_ROOT)
  if(NOT DEFINED ${input} OR "${${input}}" STREQUAL "")
    message(FATAL_ERROR "Set ${input} to run the Objective-C method check.")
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

# Finds the lines of a fixture that end with an error mark.
function(marked_lines output source)
  string(REPLACE ";" "," text "${source}")
  string(REGEX REPLACE "\r?\n" ";" text "${text}")
  set(lines "")
  set(number 0)
  foreach(line IN LISTS text)
    math(EXPR number "${number} + 1")
    if(line MATCHES "// error$")
      list(APPEND lines ${number})
    endif()
  endforeach()
  set(${output} "${lines}" PARENT_SCOPE)
endfunction()

# Checks that the annotation of a fixture reports one error for each expected line and nothing else.
# Each remaining argument is another file of the same program.
function(check_annotation name expected)
  set(fixture "${TOOLCHAIN_SOURCE_DIR}/Tests/ObjectiveCTests/${name}.swift")
  file(READ "${fixture}" source)
  set(others "${ARGN}")
  list(TRANSFORM others REPLACE "^(.+)$" "${TOOLCHAIN_SOURCE_DIR}/Tests/ObjectiveCTests/\\1.swift")
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}"
    "${TOOLCHAIN_TEST_ROOT}/AnnotationTool"
    "${fixture}" -typecheck "${fixture}" ${others} ${options}
    RESULT_VARIABLE status OUTPUT_VARIABLE document ERROR_VARIABLE error)
  if(NOT status EQUAL 0)
    message(FATAL_ERROR "The packaged compiler could not annotate ${name}.swift. ${error}")
  endif()
  string(JSON count LENGTH "${document}" diagnostics)
  set(lines "")
  if(count GREATER 0)
    math(EXPR last "${count} - 1")
    foreach(index RANGE ${last})
      string(JSON offset ERROR_VARIABLE absent GET "${document}" diagnostics ${index} offset)
      if(absent)
        message(FATAL_ERROR "The annotation of ${name}.swift has a diagnostic without a place.")
      endif()
      string(SUBSTRING "${source}" 0 ${offset} before)
      string(REGEX MATCHALL "\n" breaks "${before}")
      list(LENGTH breaks line)
      math(EXPR line "${line} + 1")
      list(APPEND lines ${line})
    endforeach()
  endif()
  # Each error appears once, so a second error for a copy of a macro fails.
  list(SORT lines COMPARE NATURAL)
  if(NOT lines STREQUAL expected)
    message(FATAL_ERROR "The annotation reports errors in ${name}.swift at the lines ${lines} \
instead of ${expected}.")
  endif()
endfunction()

# Reads a fixture and finds its marked lines.
function(read_marks output name)
  file(READ "${TOOLCHAIN_SOURCE_DIR}/Tests/ObjectiveCTests/${name}.swift" source)
  # A list in CMake drops empty elements unless each line has a character.
  string(REPLACE "\n" " \n" numbered "${source}")
  string(REPLACE "// error \n" "// error\n" numbered "${numbered}")
  marked_lines(expected "${numbered}")
  set(${output} "${expected}" PARENT_SCOPE)
endfunction()

foreach(name Calls RefusedNames)
  set(fixture "${TOOLCHAIN_SOURCE_DIR}/Tests/ObjectiveCTests/${name}.swift")
  read_marks(expected ${name})
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}"
    "${TOOLCHAIN_TEST_ROOT}/FrontendTool" -c "${fixture}" ${options} -O
    -o "${TOOLCHAIN_TEST_ROOT}/${name}.o"
    RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
  string(REGEX MATCHALL "${name}\\.swift:[0-9]+:[0-9]+: error" errors "${diagnostics}")
  list(TRANSFORM errors REPLACE "^${name}\\.swift:([0-9]+):.*$" "\\1")
  list(REMOVE_DUPLICATES errors)
  list(SORT errors COMPARE NATURAL)
  if(NOT status EQUAL 1 OR NOT errors STREQUAL expected)
    message(FATAL_ERROR "The compiler reports errors in ${name}.swift at the lines ${errors} \
instead of ${expected}. ${status} ${diagnostics}")
  endif()

  check_annotation(${name} "${expected}")
endforeach()

# The other file has local classes and errors. The annotation must not report them, and it still has
# to see that the other file connects a requirement with a method of the SDK.
read_marks(expected Adopters)
check_annotation(Adopters "${expected}" Neighbor)

# Compiles a program with new selectors, links it, and runs it. Each remaining argument is the name
# of an object and the inputs of its compilation.
function(run_program optimization)
  set(objects "")
  foreach(compilation IN LISTS ARGN)
    string(REPLACE "|" ";" inputs "${compilation}")
    list(POP_FRONT inputs name)
    list(TRANSFORM inputs REPLACE "^([A-Za-z]+)$"
      "${TOOLCHAIN_SOURCE_DIR}/Tests/ObjectiveCTests/\\1.swift")
    set(object "${TOOLCHAIN_TEST_ROOT}/${name}-${optimization}.o")
    execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}"
      "${TOOLCHAIN_TEST_ROOT}/FrontendTool" -c ${inputs} ${options} -${optimization} -o "${object}"
      RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE diagnostics)
    if(NOT status EQUAL 0)
      message(FATAL_ERROR "The packaged compiler could not compile the program with \
-${optimization}. ${status} ${diagnostics}")
    endif()
    list(APPEND objects "${object}")
  endforeach()
  set(program "${TOOLCHAIN_TEST_ROOT}/Program-${optimization}")
  execute_process(COMMAND xcrun --sdk "${TOOLCHAIN_APPLE_SDK}" clang -target ${target} ${objects}
    "-L${sdk}/usr/lib/swift" "-L${TOOLCHAIN_BOOTSTRAP_ROOT}/lib/swift/iphonesimulator"
    -Wl,-rpath,/usr/lib/swift -o "${program}" COMMAND_ERROR_IS_FATAL ANY)
  execute_process(COMMAND xcrun simctl spawn "${TOOLCHAIN_TEST_SIMULATOR}" "${program}"
    RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE error)
  if(NOT status EQUAL 0)
    message(FATAL_ERROR "The program with new selectors failed after a build with \
-${optimization}. ${status} ${error}")
  endif()
endfunction()

# The second build compiles each file on its own. All compilations must choose the same selectors.
run_program(O "Whole|Names|MoreNames|KeptNames|Delegates")
run_program(Onone "First|-primary-file|Names|MoreNames|KeptNames|Delegates"
  "Second|Names|-primary-file|MoreNames|KeptNames|Delegates"
  "Third|Names|MoreNames|-primary-file|KeptNames|Delegates"
  "Fourth|Names|MoreNames|KeptNames|-primary-file|Delegates")
message(STATUS "The packaged compiler refuses unchecked calls and gives methods new selectors.")
