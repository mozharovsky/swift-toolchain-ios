# Toolchain boundaries

The planned producer builds native Swift frontend and LLVM libraries for an arm64 iOS application.
The WebAssembly backend and LLD produce a statically linked `wasm32-unknown-wasip1` program. The open
WASM SDK supplies the guest standard library, runtime archives, and supported Foundation components.
These guest archives are compiler input data. They are not arm64 libraries. Packaging replaces the
SDK's unoptimized compiler-rt builtins with a release build of the same pinned sources. It also
patches FoundationEssentials so that a guest's current locale follows `LC_ALL` and `LANG`.

The AArch64 backend also writes arm64 Mach-O objects for iOS targets. The producer packages no SDK
modules for that target and does not link its objects.

`Toolchain.lock.json` pins source commits and the official SDK archive. The verifier checks source
and archive
identities and the target relationship. CMake owns source preparation, native builds, and explicit
consumer artifact packaging. Publication remains a separate operation.

## Producer and consumer

The producer owns upstream patches, native compiler assembly, generic macro infrastructure, SDK
packaging, and release provenance. An embedding application owns its source editor, project graph,
execution engine, resources, and any product-specific guest modules.

A future artifact release will use versioned XCFramework archives and SHA-256 checksums. It must
record the bridge ABI, native compiler revision, target SDK, notices, and tested platforms. Source
revisions and an archive checksum do not by themselves prove a reproducible native build.

## Runtime constraints

The compiler runs inside its embedding process. Ordinary source diagnostics and internal compiler
failures have different recovery contracts. LLVM fatal handlers do not generally convert assertions
into recoverable errors. Native cancellation and memory limits require their own validation.

The initial intended host is an arm64 iOS device. Simulator support is separate work. No device
support or App Store approval is established by this repository's maintenance tests.

## Next implementation work

Native build and packaging recipes are checked in with bounded contract checks. A packaging run
produces local XCFramework archives and an artifact manifest. Application execution and release
publication remain separate validation steps. Keep upstream trees, SDK downloads, native build
products, and release archives in ignored storage.
