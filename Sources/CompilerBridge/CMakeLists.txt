if(NOT TARGET swiftFrontendTool OR NOT COMMAND add_swift_host_library)
  message(FATAL_ERROR "Configure this target through the pinned Swift compiler build.")
endif()

find_package(LLD CONFIG REQUIRED
  PATHS "${TOOLCHAIN_BUILD_ROOT}/llvm-ios/lib/cmake/lld" NO_DEFAULT_PATH)

add_swift_host_library(SwiftCompilerBridge SHARED
  "${CMAKE_CURRENT_LIST_DIR}/SwiftCompilerBridge.cpp"
  "${CMAKE_CURRENT_LIST_DIR}/NativeBackend.cpp"
  "${CMAKE_CURRENT_LIST_DIR}/CompletionBackend.cpp"
  "${CMAKE_CURRENT_LIST_DIR}/CompletionRanking.cpp"
  "${CMAKE_CURRENT_LIST_DIR}/AnnotationBackend.cpp"
  "${CMAKE_CURRENT_LIST_DIR}/ObjectiveCChecks.cpp"
  "${CMAKE_CURRENT_LIST_DIR}/ObjectiveCNames.cpp"
  "${CMAKE_CURRENT_LIST_DIR}/References.cpp"
  "${CMAKE_CURRENT_LIST_DIR}/SemanticSupport.cpp"
  HAS_SWIFT_MODULES)
target_sources(SwiftCompilerBridge PRIVATE
  "${TOOLCHAIN_SWIFT_SOURCE}/lib/DriverTool/autolink_extract_main.cpp"
  "${CMAKE_CURRENT_LIST_DIR}/../NativeProfile/BundledPluginPolicy.cpp")
target_include_directories(SwiftCompilerBridge PRIVATE "${CMAKE_CURRENT_LIST_DIR}/../NativeProfile")
target_include_directories(SwiftCompilerBridge PRIVATE "${TOOLCHAIN_LLVM_SOURCE}/lld/include")
target_link_libraries(SwiftCompilerBridge PRIVATE
  swiftFrontendTool swiftCompilerModules swiftIDETool swiftIDE lldWasm lldCommon)
if(APPLE)
  target_link_libraries(SwiftCompilerBridge PRIVATE "-framework CoreFoundation")
endif()
set_target_properties(SwiftCompilerBridge PROPERTIES
  CXX_VISIBILITY_PRESET hidden VISIBILITY_INLINES_HIDDEN YES)
# The Swift and LLVM archives use default visibility. Without the list, the linker exports their
# functions and keeps all code that they reach.
target_link_options(SwiftCompilerBridge PRIVATE
  "LINKER:-exported_symbols_list,${CMAKE_CURRENT_LIST_DIR}/ExportedSymbols.txt")
set_property(TARGET SwiftCompilerBridge APPEND PROPERTY LINK_DEPENDS
  "${CMAKE_CURRENT_LIST_DIR}/ExportedSymbols.txt")

# A post-link manifest cannot silently bless a cache that packaging reads without a rebuild.
add_custom_command(TARGET SwiftCompilerBridge POST_BUILD
  COMMAND "${CMAKE_COMMAND}"
    "-DTOOLCHAIN_REPOSITORY_ROOT=${TOOLCHAIN_REPOSITORY_ROOT}"
    "-DTOOLCHAIN_SWIFT_BUILD=${CMAKE_BINARY_DIR}"
    "-DTOOLCHAIN_PLATFORM=${TOOLCHAIN_PLATFORM}"
    "-DTOOLCHAIN_NATIVE_COMPILER=${CMAKE_CXX_COMPILER_ID} ${CMAKE_CXX_COMPILER_VERSION}"
    -P "${TOOLCHAIN_REPOSITORY_ROOT}/CMake/RecordNativeCache.cmake")
set_property(TARGET SwiftCompilerBridge APPEND PROPERTY LINK_DEPENDS
  "${TOOLCHAIN_REPOSITORY_ROOT}/CMake/CacheManifest.cmake"
  "${TOOLCHAIN_REPOSITORY_ROOT}/CMake/CompilerSupportModules.cmake"
  "${TOOLCHAIN_REPOSITORY_ROOT}/CMake/RecordNativeCache.cmake")

# Module metadata may change independently of executable bytes and must refresh the cache receipt.
include("${TOOLCHAIN_REPOSITORY_ROOT}/CMake/CacheManifest.cmake")
toolchain_native_files(receipt_inputs "${CMAKE_BINARY_DIR}")
list(REMOVE_ITEM receipt_inputs "lib/libSwiftCompilerBridge.dylib")
foreach(input IN LISTS receipt_inputs)
  set_property(TARGET SwiftCompilerBridge APPEND PROPERTY LINK_DEPENDS "${CMAKE_BINARY_DIR}/${input}")
endforeach()
