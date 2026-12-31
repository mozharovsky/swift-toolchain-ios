# Consumer artifacts

The producer packages its native compiler libraries, shared macro infrastructure, standard Swift,
Observation, and Foundation macros, and the open WASM SDK. Applications keep their project sources,
execution engines, and application-specific guest modules in their own packages.

`BuildMacros.cmake` reuses the compiler's existing SwiftSyntax modules. Those modules preserve their
source import names and carry distinct compiler ABI and linker names. The macro libraries therefore
share the existing support dylibs. Their upstream source remains in the ignored source cache.

The macro entry adapter preserves the upstream server's main-actor requirement. Background calls
synchronously use the main queue. Callers must keep that queue available while awaiting compiler
work. The adapter does not add process isolation or recover from native macro crashes.

The library-plugin provider links the compiler bridge's bundled-path validator. Both native
loaders open the canonical path returned by that shared policy. Macro implementations and the
in-process server use the flat framework layout described in [Compiler bridge](CompilerBridge.md).

## Observation macros

`@Observable` moves the observers of a property into its expansion and names their original location
there. `ObservationSourcePaths.patch` makes the macro name the path that the compiler received. An
error in `didSet` then has the path of its file, as an error in any other code has. The patch also
keeps the line breaks of the observers, so errors and debug information have the right line. A path
that contains a quotation mark or a backslash keeps the upstream name, which is the module and the
file name. The manifest records the patch as `observationSourcePathsPatchSHA256`, and earlier
releases omit the field.

## Foundation macros

`BuildMacros.cmake` also builds `FoundationMacros` from the swift-foundation commit tagged
`swift-6.4.0-RELEASE`, the release that produced the pinned SDK. The library implements
`#Predicate`, `#Expression`, and `#bundle`, which swift-foundation declares as external macros of
the `FoundationMacros` module. The standalone Swift release for macOS does not include this plugin.

The build compiles the upstream sources with `FOUNDATION_MACROS_LIBRARY`, which removes their
executable entry point, as in the plugin that Swift's Linux toolchains install. It keeps
swift-foundation's Swift 5 language mode and feature flags, so upstream warnings remain warnings.

`FoundationMacroTarget.patch` selects the module that `#Predicate` and `#Expression` name by the
target of the program. A WebAssembly program gets `FoundationEssentials`, which the WASM SDK
provides. Every other target gets `Foundation`, as from Apple's plugin. A predicate can call
`evaluate` on another predicate only in the second case. The manifest records the patch as
`foundationMacroTargetPatchSHA256`, and earlier releases omit the field.

`PredicateStringComparisons.patch` adds the string comparisons that Apple's predicate macro
accepts. These are `localizedStandardContains(_:)`, `localizedCompare(_:)`, and
`caseInsensitiveCompare(_:)`. Open-source Foundation has no expressions for them, so their
expansions for WebAssembly call unqualified builders. A WebAssembly program that uses them must
import a library that declares these `PredicateExpressions` builders. The manifest records the patch
as `predicateStringComparisonsPatchSHA256`, and earlier releases omit the field.

Each slice of `MacroBuildSupport` carries the compiled sources in `Sources/FoundationMacros`.
Desktop tools that compile the same programs with the standalone release can build the plugin for
their own host from these files.

## Preparation

Start with completed device and simulator builds in one native compiler cache and the matching
Swift release toolchain. Set
`TOOLCHAIN_NATIVE_CACHE`, `TOOLCHAIN_BOOTSTRAP_ROOT`, `TOOLCHAIN_MACRO_OUTPUT`,
`TOOLCHAIN_SIMULATOR_MACRO_OUTPUT`, `TOOLCHAIN_SDK_ARCHIVE`, and `TOOLCHAIN_ARTIFACT_OUTPUT` to local
paths. The artifact output must be
a new ignored directory. An existing output is rejected so previously pinned archives remain intact.

```sh
mise exec -- cmake \
  -DTOOLCHAIN_NATIVE_CACHE="$TOOLCHAIN_NATIVE_CACHE" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -DTOOLCHAIN_MACRO_OUTPUT="$TOOLCHAIN_MACRO_OUTPUT" \
  -P CMake/BuildMacros.cmake
mise exec -- cmake \
  -DTOOLCHAIN_PLATFORM=simulator \
  -DTOOLCHAIN_NATIVE_CACHE="$TOOLCHAIN_NATIVE_CACHE" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -DTOOLCHAIN_MACRO_OUTPUT="$TOOLCHAIN_SIMULATOR_MACRO_OUTPUT" \
  -P CMake/BuildMacros.cmake
mise exec -- cmake \
  -DTOOLCHAIN_NATIVE_CACHE="$TOOLCHAIN_NATIVE_CACHE" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -DTOOLCHAIN_MACRO_OUTPUT="$TOOLCHAIN_MACRO_OUTPUT" \
  -DTOOLCHAIN_SIMULATOR_MACRO_OUTPUT="$TOOLCHAIN_SIMULATOR_MACRO_OUTPUT" \
  -DTOOLCHAIN_SDK_ARCHIVE="$TOOLCHAIN_SDK_ARCHIVE" \
  -DTOOLCHAIN_ARTIFACT_OUTPUT="$TOOLCHAIN_ARTIFACT_OUTPUT" \
  -DTOOLCHAIN_ARTIFACT_VERSION=0.1.0 \
  -P CMake/PackageArtifacts.cmake
swift run toolchain verify-artifact-manifest "$TOOLCHAIN_ARTIFACT_OUTPUT/ArtifactManifest.json"
swift run toolchain check-library-sizes "$TOOLCHAIN_ARTIFACT_OUTPUT/ArtifactManifest.json"
mise exec -- cmake -DTOOLCHAIN_ARTIFACT_OUTPUT="$TOOLCHAIN_ARTIFACT_OUTPUT" \
  -DTOOLCHAIN_BOOTSTRAP_ROOT="$TOOLCHAIN_BOOTSTRAP_ROOT" \
  -P CMake/VerifyArtifacts.cmake
```

The compiler's post-link step writes `NativeArtifacts.json` with input identities, the native
compiler, and each native library's content hash. Macro preparation verifies that receipt and records its own linked inputs.
Packaging rejects missing, stale, or modified cache files before copying them. These receipts detect
cache integrity failures and are not signed build attestations. Archive builds disable automatic Git revision lookup so upstream tools cannot report a parent checkout as the compiler source. Exact upstream commits remain in the validated manifest.

Clang reads a module file only if the compiler that wrote it has the same repository and revision in
its version text. The LLVM profile sets both from `Toolchain.lock.json`, so the compiler reads the
module files of the Swift release. Packaging fails if the bridge has other values than the bootstrap
clang.

The SDK archive must match the exact SHA-256 in `Toolchain.lock.json`. Packaging never reads an
installed Apple SDK as guest input. Xcode supplies the SDK only when compiling native libraries
and the small resource anchor.

The artifact manifest records `nativeCompiler`, the compiler identity and version that built the
native libraries. Packaging requires the device and simulator receipts to name the same compiler.
Manifests from releases before this record omit the field.

Artifact schema 2 requires device and simulator slices for every framework. Each slice records its
XCFramework identifier, native compiler triple, executable checksum, and executable size. Schema 1
metadata remains readable for existing device-only releases. The toolchain input lock and notice
index have independent schemas.

## Size limits

`LibrarySizeLimits.json` gives the largest size in bytes of each framework's executable on a device.
`toolchain check-library-sizes` prints the size of every framework. It fails if one is above its
limit, if a framework has no limit, or if a limit names no framework. Run it before you publish a
release. The workflow `Library sizes` repeats it for a published release.

If a framework must grow, raise its limit in the change that makes it larger. If a change makes it
smaller, lower the limit to about two percent above the new size.

## Read a crash report

A crash report of an application gives only addresses for the frameworks. The dSYMs of the same
release turn them into the names of functions. They have no source lines, because the libraries are
built without debug information.

Find the framework in the section `Binary Images` of the report. Its line has the address where the
framework was loaded and its UUID. Compare the UUID, and then pass both addresses to `atos`:

```sh
symbols=LibrarySymbols/ios-arm64/SwiftCompilerBridge.framework.dSYM
xcrun dwarfdump --uuid "$symbols"
xcrun atos -arch arm64 -o "$symbols/Contents/Resources/DWARF/SwiftCompilerBridge" \
  -l LOAD_ADDRESS ADDRESS
```

An application can also copy the dSYMs of `ios-arm64` into the folder `dSYMs` of its Xcode archive.
Xcode then resolves the names in its own crash reports.

## Guest builtins

Swift's WASM SDK build configures the compiler-rt builtins without a CMake build type, so the SDK's
`libclang_rt.builtins-wasm32.a` is compiled without optimization. Guest programs call these
builtins for checked 64-bit multiplication, 128-bit integer division, the `long double` arithmetic
in `printf`, and other operations that WebAssembly lacks as instructions.

Packaging rebuilds that archive once from `compiler-rt` in the prepared llvm-project source. The
build keeps the upstream WASI options and adds the `Release` build type, which compiles with `-O3`.
It uses the bootstrap release's clang, whose version line must name the pinned llvm-project
revision. Packaging rejects LLVM patches that change compiler-rt, so the sources match that
revision. A source prefix map keeps the checkout path out of the archive's abort messages. The same
inputs therefore produce identical archive bytes. The build compiles about 150 small C files.

Each SDK slice replaces its archive only after a comparison with the bootstrap's LLVM tools. Both
archives must contain the same members and define the same global symbols with the same binding.
The rebuilt archive may drop external references but must not add any. The WASI target, the
archive's location in the payload, and the bridge ABI stay unchanged.

The manifest's `guestBuiltins` record names the payload path, the source revision, the build type,
and the compiler. It also records the replaced archive's digest, the packaged archive's digest, and
the number of defined symbols. Archive verification checks that digest and count in both SDK
slices. Manifests from earlier releases omit the record and ship the SDK's original archive. The
artifact schema version remains 2.

## Guest Foundation

Swift's WASM SDK ships a FoundationEssentials whose current locale is always `en_001`. Packaging
patches `libFoundationEssentials.a` so that a guest's current locale and preferred languages follow
the `LC_ALL` and `LANG` environment variables. A host passes the device locale in one of them when
it starts a guest. Guests that receive neither variable keep `en_001`. The time zone already follows
`TZ` and the calendar follows the locale, so neither needs a patch.

Packaging compiles the module's sources from the pinned swift-foundation revision twice with the
bootstrap Swift release. The options follow the SDK's static Release build with whole-module
optimization. The first build omits the patch and must reproduce every SDK member's size and symbol
table. Objects differ from the SDK's only in a module hash that covers the compiler version and the
build's paths. Packaging compiles with paths relative to its work directory, so the same inputs
produce identical archive bytes in any checkout.

The second build applies `LocaleEnvironment.patch` and must produce the same compiled module. Only
the members whose bytes changed replace the SDK's members, which keeps the archive's other members,
member order, and format. Whole-module optimization inlines the locale code into about ten members.

The manifest's `guestFoundation` record names the payload path, the source revision, the patch
digest, the compiler, and the replaced members. It also records the replaced and packaged archive
digests. Archive verification checks the packaged digest in both SDK slices. Manifests from earlier
releases omit the record.

## Layout and validation

`Frameworks` separates device and simulator frameworks under their XCFramework slice identifiers.
`XCFrameworks` combines both arm64 environments with rewritten install names. `Archives` contains ZIP files for SwiftPM binary targets. `ArtifactManifest.json`
records configuration, patch, SDK, archive, and executable identities. The generated `Package.swift`
exposes one local `SwiftCompilerArtifacts` product for integration checks.

The manifest's `bridgeABI` repeats the version in the bridge header that the libraries were built
with. Versions 4 and 5 add arguments and no entry point. Version 6 removes the linker and the
object reader.

`Sources/CompilerBridge/ExportedSymbols.txt` lists the functions that the compiler bridge exports.
The linker removes code that none of them can reach. Packaging and verification fail if the library
exports other functions than the list. To verify a release from before the list, check out its tag.

Packaging removes the symbols that the dynamic loader does not read from staged framework copies
with `strip -rSTx`. It checks that the exports, the imports, and the UUID remain identical and that
each binary's size does not increase before replacing the staged file. Archive and executable
checksums describe the resulting binaries. Applications sign their embedded frameworks after
packaging.

`LibrarySymbols.zip` holds the removed names as one dSYM for each framework and slice. The manifest
records the archive as `librarySymbols`. Earlier releases omit the record.

Every file in an archive has the time of the producer commit, and `Info.plist` lists the device slice
first. Packaging the same binaries again from the same commit gives the same archive checksums.

The manifest records `tupleArgumentLabelsPatchSHA256` for the type checker fix in
`TupleArgumentLabels.patch`. Manifests from earlier releases omit it. Their compilers crash on a
call such as `add((b: 1, a: 2))`.

The manifest records `existentialMetatypeConformancesPatchSHA256` for the optimizer fix in
`ExistentialMetatypeConformances.patch`. Manifests from earlier releases omit it. If optimization is
on, their compilers crash on a cast such as `Int.self as? any Hashable.Type`.

The manifest records `noncopyableTypeCastsPatchSHA256` and `noncopyableForcedCastsPatchSHA256` for
the optimizer fixes in `NoncopyableTypeCasts.patch` and `NoncopyableForcedCasts.patch`. Manifests
from earlier releases omit them. If optimization is on, their compilers can accept a cast of a
noncopyable type to a copyable metatype, or crash on it.

The manifest records `inlinedCallFilesPatchSHA256` for the debug information fix in
`InlinedCallFiles.patch`. Manifests from earlier releases omit it. If code after a `#sourceLocation`
directive calls a function that their compilers inline, the debug information can name the wrong
file for the call.

The manifest records `objectiveCAsyncThunksPatchSHA256` for the fix in
`ObjectiveCAsyncThunks.patch`. Manifests from earlier releases omit it. Their compilers crash on an
`async` method that Objective-C can call if it runs on the actor of its caller and takes a value such
as a `Date`.

The manifest records `resultBuilderClosureErrorsPatchSHA256` for the type checker fix in
`ResultBuilderClosureErrors.patch`. Manifests from earlier releases omit it. Their compilers can
crash instead of reporting an error in the closure of a `#Preview`.

The manifest records `indirectGuaranteedArgumentsPatchSHA256` for the optimizer fix in
`IndirectGuaranteedArguments.patch`. Manifests from earlier releases omit it. In a program that their
compilers optimize, a value can end while a call still uses it. For example, a string that the
program inserts into its own copy can lose its text.

The manifest records `objectiveCGenericCastsPatchSHA256` for the change in
`ObjectiveCGenericCasts.patch`. Manifests from earlier releases omit it. Their compilers remove a cast
between two types of the same generic Objective-C class, so an application cannot check it.

The manifest records `referenceStorageComparisonPatchSHA256` for the type checker fix in
`ReferenceStorageComparison.patch`. Manifests from earlier releases omit it. Their compilers end the
process if they compare two `weak` or `unowned` members with the same name and different types.

The manifest records `completionResultsPatchSHA256` for the change in `CompletionResults.patch`.
Manifests from earlier releases omit it. Their completion rows never carry `unsafe`. Their
descriptions write the name of a parameter without a label as if it were a label, as in
`font(font: Font?)`. They show only the label of a parameter that has a label and a name.

The manifest records `missingMemberErrorsPatchSHA256` for the type checker fix in
`MissingMemberErrors.patch`. Manifests from earlier releases omit it. Their compilers report "failed
to produce diagnostic for expression" for some uses of a missing member.

The manifest records `typeSizeLimitsPatchSHA256` for the errors of `TypeSizeLimits.patch`. Manifests
from earlier releases omit it. Their compilers report no error for a value of 512 MiB or more, or for
a class with an instance of 4 GiB or more.

The manifest records `typeSizeLimitOptionPatchSHA256` for the option `-type-size-limit` of
`TypeSizeLimitOption.patch`. Manifests from earlier releases omit it. Their compilers reject the
option.

The manifest records `alwaysWarnDeprecatedPatchSHA256` for the option `-always-warn-deprecated-prefix`
of `AlwaysWarnDeprecated.patch`. Manifests from earlier releases omit it. Their compilers reject the
option.

The native profile records `restrictedSwiftPatchSHA256` and `restrictedLLVMPatchSHA256` with
`bundledMacroPatchSHA256`. Metadata validation requires the complete group when any member is
present and checks each digest's syntax. Earlier manifests can omit the group. Native receipts
also bind the profile source and configuration so packaging cannot reuse a broader compiler build.

`Development/MacroBuildSupport` separates native SwiftSyntax modules and matching support libraries
under `ios-arm64` and `ios-arm64-simulator`. Each directory includes compatibility metadata and open
C-shim headers for building additional bundled macro implementations. It also includes the
Foundation macro sources, which archive verification requires to match in both directories. Its ZIP
has a separate manifest record and is not part of the app's SwiftPM product. This lets a consumer
update its own native macro library without rebuilding the compiler or shipping build-only inputs
in the application.

`Licenses/NativeNotices.json` records additional license text selected from pinned native source
files. These entries include the xxHash, regular-expression, and Unicode conversion notices within
LLVM. Packaging verifies the source-file hash, complete declared comment range, selected-text hash,
and packaged notice before adding the entries to `NativeSources.json`. It removes comment delimiters
and one formatting space after each leading star, trims trailing line whitespace, and retains the
remaining text. Archive verification checks every copied notice in both native and target inventories.

The compiler framework declares file metadata access for container-scoped source and module loading.
Its disk-space declaration covers LLVM's cache pruning when the consumer enables an on-disk linker
cache. That path removes cached files based on available capacity before retaining more output.
These declarations require compiler inputs and caches to stay within the consumer's containers.
Consumers must keep capacity metadata and capacity-derived cache diagnostics on the device.

The iOS profile queries path locality through CoreFoundation resource metadata. Open descriptors
use `fgetattrlist` with only the returned-attribute mask and volume mount flags, so an unlinked file
retains its locality without requesting capacity. `AppleFileSystemMetadata.patch` selects that
adapter without changing LLVM's other platform implementations. A new native build is required
after this patch or its adapter changes. The native receipt and release manifest record the patch
identity. Older artifact manifests may omit that field.

SDK resources live inside `SwiftCompilerSDK.framework/Payload`. Serialized Swift modules and static
archives are stored as binary LZFSE files. Xcode strips native-module filenames during artifact
processing. App Store validation rejects standalone libraries in an application bundle and treats
every static archive as one, whatever its members contain.

Packaging encodes every file named `*.swiftmodule` or `*.a`, including archives without members.
The encoded file stays in the same directory, and `.compilerdata` replaces the original extension.
For example, `libc.a` becomes `libc.compilerdata`. Packaging fails when two files would share an
encoded path, including paths that differ only in case.

`Materialization.json` uses schema version 3 and declares `encoding` as `lzfse`. Its `encodedFiles`
array holds one record for each encoded file. A record contains the restored path, the encoded path,
the SHA-256 of the restored bytes, and `decodedByteCount`. A file must decode to exactly that byte
count, from 1 through 128 MiB, before the consumer checks its digest. A consumer restores every
record the same way before the compiler or linker reads its path. The `guestBuiltins` and
`guestFoundation` records also describe restored archive bytes.

Archive verification requires one complete LZFSE stream and rejects trailing encoded bytes. It
rejects a schema 3 payload that contains a file named `*.a` or a file that starts with the signature
of a regular or thin archive. It checks the guest builtins and FoundationEssentials archives after
restoring them. Independent archive verification also accepts schemas 1 and 2 for existing releases.

Packaging and verification build the maintenance executable and use its `payload-codec` command.
Both operations select Swift from `TOOLCHAIN_BOOTSTRAP_ROOT` and require the release recorded in
`Toolchain.lock.json` before building the codec.
Apple's Compression framework supplies LZFSE. This host-side operation does not rebuild the native
compiler or modify the file's restored bytes.
The remaining SDK contents keep the open toolchain layout, except `WASI.sdk/bin`. Packaging omits that
directory because it holds host configuration scripts that a device never runs. License texts and their source identities
are included in the same payload. Notice text preserves upstream terms and copyright statements. Trailing whitespace is normalized, and the index records both the original selected-text digest and the packaged-file digest.

Metadata verification checks names and version relationships. `VerifyArtifacts.cmake` independently
extracts archives, checks byte hashes, validates platform markers and the native dependency closure,
and restores each encoded SDK file to verify its original bytes. Packaging and archive validation
reject imports for process creation and instruction-cache or JIT operations that the current native
profile excludes. These checks permit the normal data-mapping and bundled-library APIs.
Application integration must also check the SDK after Xcode copies the frameworks.
The configuration-only fixture and macro threading
fixture do not claim execution of the iOS compiler.

A public release additionally needs reviewed archive contents and explicit publication. Preparation
does not upload binaries. Native library sizes exclude SDK resources and any cache a consumer creates.
Build success and metadata checks do not establish device execution or App Store acceptance.

The compiler's native SwiftSyntax support and library-plugin provider use prefixed framework and ABI
names. A consumer can therefore include the regular SwiftSyntax source package for parsing and
source preparation without colliding with compiler-internal targets or symbols.
