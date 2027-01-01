# Building the compiler libraries

The producer uses CMake and Ninja. Source identities and archive SHA-256 values come from
`Toolchain.lock.json`. The LLVM profile builds only the AArch64 backend, so the compiler writes
Mach-O objects for arm64 targets. It cannot compile a program to WebAssembly. The compiler itself
runs on an arm64 iOS device or Apple silicon simulator with the deployment version recorded in the
lock file. The source lock keeps the device triple as the base identity. Simulator builds append
`-simulator` and select the iPhone Simulator SDK.

## Bounded repository checks

The standard check includes the Swift maintenance package and small native bridge contract tests.
It does not acquire or build the upstream compiler.

```sh
mise install --locked
mise run check
```

Run only the native contract checks with `mise run native-check`. They use sanitizers on the build
machine. On macOS they also check C and C++ formatting with the selected Xcode clang-format.

## Native production graph

The initial producer requires an Apple silicon Mac, the selected Xcode SDK, and the Swift release
matching `swiftVersion` in the lock file. `TOOLCHAIN_BOOTSTRAP_ROOT` is that release toolchain's
`usr` directory. The repository does not choose or replace the machine's Xcode installation.

Swift 6.4.0 archives use three numeric components while the standalone compiler reports
`Swift 6.4 (swift-6.4-RELEASE)`. Bootstrap validation accepts either complete release spelling.
It rejects Xcode builds, development snapshots, and a different patch release.

Configure the explicit compiler targets after selecting those tools. The command below uses the
caller's `TOOLCHAIN_BOOTSTRAP_ROOT` environment variable as an input path.

```sh
mise exec -- cmake -S . -B .cache/compiler-plan -G Ninja \
  -DBUILD_TESTING=OFF \
  -DTOOLCHAIN_ENABLE_COMPILER_BUILD=ON \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -DTOOLCHAIN_BUILD_JOBS=4
```

Set `TOOLCHAIN_PLATFORM=simulator` and use a separate CMake plan directory to build the simulator
variant. The default is `device`. Both plans can share `TOOLCHAIN_CACHE_ROOT` for pinned source
archives. Native objects and receipts live in separate `device` and `simulator` build directories. The
native receipt identity includes the selected platform. Source preparation uses one shared CMake
graph for each pinned source identity. Its completion stamps prevent extraction and patching when
a second native plan first consumes that source tree. Never run both plans against shared source
preparation concurrently.

Configuration validates the bootstrap release and creates the graph. It does not download sources
or start compiler builds. The default build also leaves those explicit targets untouched.

Prepare source archives separately. CMake reuses a downloaded archive only when its SHA-256 matches.
Each checkout is isolated by source identity. Swift and LLVM identities also include a
digest of every patch applied to their sources.

```sh
mise exec -- cmake --build .cache/compiler-plan --target toolchain-sources --parallel 2
```

The source target extracts the pinned compiler inputs and applies their recorded patches.
Those patches select the immediate-execution setting and the iOS filesystem and native profiles.
Source preparation does not fetch a consumer project or copy an Apple SDK.

The following is a large native build. Establish a CPU, disk, and memory budget before running it.
Four jobs are allowed inside the active stage, native stages run in sequence, and LLVM and Swift
links use one slot. This command is not called by normal pull request checks.

```sh
mise exec -- cmake --build .cache/compiler-plan --target toolchain-compiler --parallel 1
```

The stages build host TableGen tools, required iOS LLVM/Clang libraries, the static iOS cmark
library, and the Swift frontend with the real bridge. Release builds turn off `assert`, but the
checks that Swift writes with its `ASSERT` macro stay on and stop the process before a violated
invariant leads to undefined behavior.

LLVM and Clang are compiled with `-Os`, and Swift's libraries keep Swift's own options. The bridge
is about 17 MB smaller than with `-O3` for LLVM and Clang. In a simulator, 18 small programs took
2 to 3 percent more processor time to compile.

Every stage compiles with the clang of the Xcode that `xcrun` selects. The lookup names Xcode's
default toolchain, so neither a `cc` or `c++` earlier on `PATH` nor a Swift toolchain chosen through
`TOOLCHAINS` takes part. The native build directory key includes that compiler's version, so a
different Xcode builds in its own directory instead of reusing objects from another compiler. The
native receipt records the compiler identity and version, such as `AppleClang 21.0.0.21000123`.

Native build directories are keyed by the input and patch identities. Repeated explicit builds let
the underlying build systems check source and configuration changes.

The main output is `libSwiftCompilerBridge.dylib` under the generated `swift-ios/lib` directory.
Compiler support libraries are under `swift-ios/lib/swift/host/compiler`. The initial target does not
package XCFrameworks or produce the native macro-server bundle. Those artifact composition steps follow after the library build is validated.

## Upstream profile checks

The separate profile test project compiles the patched LLVM process, mapped-memory, and library
implementations with Swift's patched process entry points. It checks their refusal behavior and
ordinary data mappings on the build machine. It does not build the complete compiler.

Set `TOOLCHAIN_LLVM_SOURCE` and `TOOLCHAIN_SWIFT_SOURCE` to their verified, patched source
directories from source preparation. Set `LLVM_DIR` to `host-tools/lib/cmake/llvm` inside the
configured native build root after building `host-tools`. The host support archives must match
the pinned source revision. The test project adopts their RTTI and exception settings.

```sh
mise exec -- cmake -S Tests/NativeProfileTests/Upstream -B .cache/native-profile-check -G Ninja \
  -DLLVM_DIR="$LLVM_DIR" \
  -DTOOLCHAIN_LLVM_SOURCE="$TOOLCHAIN_LLVM_SOURCE" \
  -DTOOLCHAIN_SWIFT_SOURCE="$TOOLCHAIN_SWIFT_SOURCE"
mise exec -- cmake --build .cache/native-profile-check --parallel 4
mise exec -- ctest --test-dir .cache/native-profile-check --output-on-failure
```

Run these checks after changing a native profile patch. A configuration or compile failure stops
the relevant command. A failed runtime expectation produces a failing CTest result.

## arm64 object check

This check runs the packaged simulator compiler in an iOS Simulator. It compiles
`Tests/CodegenTests/Counter.swift` for `arm64-apple-ios26.0` with the bootstrap release's standard
library modules and an empty SDK directory. The object must be an arm64 iOS object that defines the
fixture's symbols. Its code must equal the code that the bootstrap release writes for the same
arguments. Set `TOOLCHAIN_ARTIFACT_OUTPUT` to a packaging output and `TOOLCHAIN_TEST_SIMULATOR` to
the identifier of a booted simulator.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/arm64-object-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/Arm64Objects.cmake
```

A compiler built without the AArch64 backend fails this check. Configuring the repository with
`TOOLCHAIN_TEST_FRAMEWORKS`, `TOOLCHAIN_TEST_SIMULATOR`, and `TOOLCHAIN_BOOTSTRAP_ROOT` also
registers the check as a CTest target. A passing check is simulator evidence. It does not establish
execution on a device.

## Annotation location check

This check annotates `Tests/AnnotationTests/Expansions.swift` with the packaged simulator compiler.
Three properties in the file have a macro that copies them, and the compiler reports a warning in
each property and in each copy. The check compares the offsets of all six warnings with their
places in the file, and the reported code with the text that the macro copied. It uses the inputs of
the arm64 object check, and the same configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/annotation-location-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/AnnotationLocations.cmake
```

## Objective-C method check

This check runs the packaged simulator compiler with the
[options for Objective-C methods](CompilerBridge.md#objective-c-methods). `Calls.swift` and
`RefusedNames.swift` in `Tests/ObjectiveCTests` mark each line that needs an error. The frontend and
the annotation must report errors at these lines and nowhere else. The check also annotates
`Adopters.swift` beside `Neighbor.swift`, which has errors of its own, and none of them may appear.

`Names.swift`, `MoreNames.swift`, `KeptNames.swift`, and `Delegates.swift` are a program that
inspects its own selectors. The check builds it as one module with `-O` and file by file without
optimization, links it, and runs it.

The check reads the iOS Simulator SDK of the selected Xcode. Its other inputs are those of the arm64
object check, and the same configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/objective-c-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/ObjectiveCMethods.cmake
```

## Build reference check

This check builds the program of the last check with `-bridge-references-path=PATH`. The references
in the file must be equal to those of an annotation of each source file, also if the program has an
error. A build without the option must write the same object. The check takes the same inputs, and
the same configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/build-reference-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/BuildReferences.cmake
```

## Asynchronous Objective-C method check

This check compiles `Tests/ObjectiveCTests/AsyncMethods.swift` with the packaged simulator compiler,
with `-O` and with `-Onone`, links the program, and runs it. The program turns on
`NonisolatedNonsendingByDefault`. A compiler without `ObjectiveCAsyncThunks.patch` crashes on its
methods. The program calls each method from the main actor, from another actor, and from Objective-C.
The method must receive the value and run on the actor of a Swift caller. A call from Objective-C has
no actor.

The check reads the iOS Simulator SDK of the selected Xcode. Its other inputs are those of the arm64
object check, and the same configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/async-method-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/ObjectiveCAsyncMethods.cmake
```

## Generic Objective-C cast check

This check compiles `Tests/ObjectiveCTests/GenericCasts.swift` with the packaged simulator compiler
and runs the program, with `-Onone`, `-O`, and `-Osize`. The program casts objects to types with other
type arguments. It counts the calls of the Swift runtime and prints the names of the casts without a
call. With `-O` and `-Osize`, casts to an equal type and to the exact superclass type must have
none, and every other cast must have one. The check uses the inputs of the indirect argument check,
and the same configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/generic-cast-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/ObjectiveCGenericCasts.cmake
```

## Result builder check

This check compiles `Tests/DiagnosticTests/BuilderClosures.swift` with the packaged simulator
compiler. Each closure in the file has a statement without a shape and an error mark on its line. The
compiler must report one error at each mark and no other error. A compiler without
`ResultBuilderClosureErrors.patch` crashes. The check uses the inputs of the arm64 object check, and
the same configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/result-builder-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/ResultBuilderClosures.cmake
```

## Marked error checks

These checks compile a file in `Tests/DiagnosticTests` with the packaged simulator compiler. The
compiler must report the marked errors and no other error. The checks use the inputs of the result
builder check, and the same configuration registers one check for each file with CTest.

- `WeakMembers` reads `weak` and `unowned` members whose name has two declarations with different
  types. A compiler without `ReferenceStorageComparison.patch` ends at the first such member.
- `MissingMembers` reads members that do not exist, before `?.`, before a call with an unwrapped
  argument, and in the initial value of a property with a wrapper. A compiler without
  `MissingMemberErrors.patch` reports that it failed to produce a diagnostic.
- `TernaryFunctions` uses functions in `?:` where the context does not decide between two types. The
  file also has the closures that the errors name. A compiler without `TernaryFunctionErrors.patch`
  reports that it failed to produce a diagnostic.
- `TernaryPlaces` uses a function in `?:` in 23 places of a SwiftUI program, such as a stack, a tab,
  and a window. It reads the SDK of the iOS Simulator.
- `NumberConversions` mixes integers and floating-point numbers in calls of functions with one form
  for each. A compiler without `NumberConversionErrors.patch` names the floating-point number or
  reports that no form matches.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" -DTOOLCHAIN_TEST_FIXTURE=MissingMembers \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/marked-error-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/MarkedErrors.cmake
```

## Type size check

This check compiles `Tests/DiagnosticTests/TypeSizes.swift` with the packaged simulator compiler, once
for each condition in the file. Each condition declares one type. The compiler must report the error
that the comment of the type names, and it must accept the types without a comment. A compiler without
`TypeSizeLimits.patch` ends the process at three of the types, and it reports no error for the others.
Some conditions pass `-type-size-limit`. A compiler without `TypeSizeLimitOption.patch` rejects it.
The check needs almost 6 GB of memory. It uses the inputs of the result builder check, and the same
configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/type-size-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/TypeSizes.cmake
```

## Deprecated use check

This check compiles `Tests/DiagnosticTests/DeprecatedUses.swift` with the packaged simulator compiler,
with and without `-always-warn-deprecated-prefix`. It compiles the file eight times each way. The uses
in the file are then in a type without an attribute, in a deprecated, an unavailable, and an obsoleted
type, and in a type with `@diagnose` and each of its three behaviors. The last build adds
`-warn-soft-deprecated` to the deprecated type.

With the option, the compiler must report a warning at each marked line. All other diagnostics must be
the same without it, with one exception. If a declaration has two deprecations, only the build without
the option can report the other message. The option must change nothing in an unavailable or obsoleted
type, and nothing at the lines that never run.

A compiler without `AlwaysWarnDeprecated.patch` rejects the option. The check uses the inputs of the
result builder check, and the same configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/deprecated-use-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/DeprecatedUses.cmake
```

## Constant range check

This check compiles `Tests/DiagnosticTests/ConstantRanges.swift` with the packaged simulator
compiler. The file calls functions that require a constant range. A comment with `^` marks the place
of each warning. The compiler must report these warnings at the marked lines and columns, and
nothing else in this file. If a macro copies such a range, the compiler warns about the copy too. The
check ignores that warning. The compiler of Xcode 27.2 reports the same places and texts.

A compiler without `ConstantRangeWarnings.patch` reports no warning. The check uses the inputs of
the result builder check, and the same configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/constant-range-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/ConstantRanges.cmake
```

## Completion row check

This check completes in `Tests/CompletionTests/Rows.swift` with the packaged simulator compiler. It
compares the rows of the type `Shelf` with `Tests/CompletionTests/Rows.txt`. Each line holds the
name, the description, and the inserted text of a row, and `unsafe` if the row carries that key. The
check then completes a function and an initializer of the standard library in two processes, and the
second one must read the rows from the module cache on disk. It also completes a function as a call
and as a reference. At last, it compares the kinds of two positions after an at sign and of the
start of a computed property. The check uses the inputs of the result builder check, and the same
configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/completion-row-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/CompletionRows.cmake
```

## Indirect argument check

This check compiles `Tests/CodegenTests/IndirectArguments.swift` with the packaged simulator compiler
and runs the program, with `-Onone`, `-O`, and `-Osize`. Two calls in the program take a value by
address and release the last other reference to it. A compiler without
`IndirectGuaranteedArguments.patch` gives the wrong output with optimization. The check reads the iOS
Simulator SDK of the selected Xcode. Its other inputs are those of the arm64 object check, and the
same configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/indirect-argument-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/IndirectArguments.cmake
```

## Inlined call check

This check compiles `Tests/CodegenTests/InlinedCalls.swift` for arm64 iOS with the packaged simulator
compiler and `-O`. The file has an inlined call after a `#sourceLocation` directive, and the debug
information must name the file of the directive for it. A compiler without `InlinedCallFiles.patch`
names the file of the function. The other inlined call is in a thunk, which must stay without a file.
The check uses the inputs of the arm64 object check, and the same configuration registers it with
CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/inlined-call-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/InlinedCallFiles.cmake
```

## Stack argument check

This check compiles `Tests/CodegenTests/StackArguments.swift` for arm64 iOS with the packaged simulator
compiler, `-O`, and `-aarch64-emit-stack-argument-sizes`. It reads the section `__LLVM,__stack_args` of
the object file. Each entry must name a call, and the sizes must be those in the comments of the
source. Each function must have a record, except for one with inline assembly that the compiler does not know. A compiler without `StackArgumentSizes.patch` rejects the option.
The check uses the inputs of the arm64 object check, and the same configuration registers it with
CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/stack-argument-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/StackArguments.cmake
```

## Stack object check

This check compiles `Tests/CodegenTests/StackObjects.swift` with the packaged simulator compiler and
`-O`. It reads the optimized code of each function and finds the object that the function creates. The
object must be on the stack or on the heap, as the comment of the function says. A compiler without
`StackObjects.patch` puts six of the eight objects with a written `deinit` on the stack. The actor and
the object below `NSObject` are on the heap with every compiler.

The file `StackObjectsModule.swift` in the same directory has the superclasses from another module. The
check reads the iOS Simulator SDK of the selected Xcode. Its other inputs are those of the arm64 object
check, and the same configuration registers it with CTest.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/stack-object-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/StackObjects.cmake
```

## Existential metatype check

This check compiles `Tests/CodegenTests/ExistentialMetatypeCasts.swift` with the packaged simulator
compiler for arm64 iOS, with `-O` and with `-Osize`. A compiler without
`ExistentialMetatypeConformances.patch` crashes on the casts in the file.

The check also builds the programs in the same directory whose names start with `Noncopyable`, links
them, and runs them. Two programs must end normally with the patches for casts of
noncopyable types. The forced cast must trap. The programs whose casts only the runtime decides must
trap at the copy.

The check reads the iOS Simulator SDK of the selected Xcode. Its other inputs are those of the arm64
object check.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/existential-metatype-check" \
  -DTOOLCHAIN_TEST_FRAMEWORKS="$TOOLCHAIN_ARTIFACT_OUTPUT/Frameworks/ios-arm64-simulator" \
  -DTOOLCHAIN_TEST_SIMULATOR="$TOOLCHAIN_TEST_SIMULATOR" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/ExistentialMetatypeCasts.cmake
```

Configuring the repository with these inputs also registers the check as a CTest target.

## Foundation macro target check

This check compiles the patched Foundation macros for the build machine and expands `#Predicate` and
`#Expression` for an arm64 and a wasm32 target. It needs no native build. Set
`TOOLCHAIN_TEST_FOUNDATION_SOURCE` to the pinned swift-foundation directory from source
preparation.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/foundation-target-check" \
  -DTOOLCHAIN_FOUNDATION_SOURCE="$TOOLCHAIN_TEST_FOUNDATION_SOURCE" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/FoundationMacroTargets.cmake
```

Configuring the repository on macOS with `TOOLCHAIN_TEST_FOUNDATION_SOURCE` and
`TOOLCHAIN_BOOTSTRAP_ROOT` also registers the check as a CTest target.

## Observation macro path check

This check compiles the patched Observation macros for the build machine. It then compiles a class
with an error in `willSet` and in `didSet` from two folders with the same file name, and compares
the paths and lines of the errors. `Tests/ObservationMacroTests/Layouts.swift` has observers with
different layouts. The check compares the lines of their code in errors and in the debug information
with the lines in the file. It needs no native build. Set `TOOLCHAIN_TEST_SWIFT_SOURCE` to the
pinned Swift directory from source preparation.

```sh
mise exec -- cmake -DTOOLCHAIN_SOURCE_DIR="$PWD" \
  -DTOOLCHAIN_TEST_ROOT="$PWD/.cache/observation-path-check" \
  -DTOOLCHAIN_SWIFT_SOURCE="$TOOLCHAIN_TEST_SWIFT_SOURCE" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P Tests/CMakeTests/ObservationMacroPaths.cmake
```

Configuring the repository on macOS with `TOOLCHAIN_TEST_SWIFT_SOURCE` and
`TOOLCHAIN_BOOTSTRAP_ROOT` also registers the check as a CTest target.

## Evidence boundaries

The source target and patch application can be validated without compiling LLVM. Contract tests
exercise the bridge with a test backend. A real backend object build requires matching generated
upstream headers, and a library link additionally requires the native dependency archives.

A completed clean build of these recipes, execution on a physical iPhone, and validation of a
redistributable artifact are separate results. Existing compatible libraries can help check a small
bridge change, but their reuse is not evidence of a clean build from these recipes. Prefix maps
reduce machine-path exposure. Release archives still require an explicit content and symbol audit.
