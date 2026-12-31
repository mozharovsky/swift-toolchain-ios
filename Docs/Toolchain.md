# Toolchain boundaries

This repository builds the Swift frontend and the AArch64 backend of LLVM as libraries for an arm64
iOS application. The compiler writes arm64 Mach-O objects for iOS targets. A release contains no SDK
modules for that target, and the compiler does not link its objects.

`Toolchain.lock.json` pins source commits. It also names the official WASM SDK of the same Swift
release. That record remains from the releases that wrote WebAssembly, and no recipe downloads the
SDK. The verifier checks both identities and the target relationship. CMake owns source preparation,
native builds, and the packaging of the archives. Publication is a separate step.

## Producer and consumer

This repository owns upstream patches, native compiler assembly, generic macro infrastructure, and
release provenance. An embedding application owns its source editor, project graph, resources, and
the modules that its programs import.

A release has XCFramework archives with SHA-256 checksums. Its manifest records the bridge ABI and the
identities of the configuration, patches, archives, and executables. Source revisions and an archive
checksum do not by themselves prove a reproducible native build.

## Runtime constraints

The compiler runs inside its embedding process. Ordinary source diagnostics and internal compiler
failures have different recovery contracts. LLVM fatal handlers do not generally convert assertions
into recoverable errors. Native cancellation and memory limits require their own validation.

The host is an arm64 iOS device or an iOS Simulator on Apple silicon, with the deployment version in
the lock file. Release notes report the tests that were done for a release. If they do not mention a
device, assume that none was used. The checks of this repository establish neither device support nor
App Store approval.
