# Toolchain boundaries

The planned producer builds native Swift frontend and LLVM libraries for an arm64 iOS application.
The AArch64 backend writes arm64 Mach-O objects for iOS targets. The producer packages no SDK
modules for that target and does not link its objects.

`Toolchain.lock.json` pins source commits. It also names the official WASM SDK of the same Swift
release, because consumers read that identity in the artifact manifest. No recipe downloads the SDK.
The verifier checks both identities and the target relationship. CMake owns source preparation, native builds, and explicit
consumer artifact packaging. Publication remains a separate operation.

## Producer and consumer

The producer owns upstream patches, native compiler assembly, generic macro infrastructure,
and release provenance. An embedding application owns its source editor, project graph, resources,
and the modules that its programs import.

A future artifact release will use versioned XCFramework archives and SHA-256 checksums. It must
record the bridge ABI, native compiler revision, notices, and tested platforms. Source revisions and
an archive checksum do not by themselves prove a reproducible native build.

## Runtime constraints

The compiler runs inside its embedding process. Ordinary source diagnostics and internal compiler
failures have different recovery contracts. LLVM fatal handlers do not generally convert assertions
into recoverable errors. Native cancellation and memory limits require their own validation.

The initial intended host is an arm64 iOS device. Simulator support is separate work. No device
support or App Store approval is established by this repository's maintenance tests.

## Next implementation work

Native build and packaging recipes are checked in with bounded contract checks. A packaging run
produces local XCFramework archives and an artifact manifest. Application execution and release
publication remain separate validation steps. Keep upstream trees, native build
products, and release archives in ignored storage.
