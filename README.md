<h1 align="center">swift-toolchain-ios</h1>

<p align="center">
  <strong>The Swift compiler as a library for iOS apps.</strong><br>
  Your app compiles Swift code on the iPhone, without a Mac and without a server.
</p>

<p align="center">
  <a href="https://github.com/mozharovsky/swift-toolchain-ios/releases">Releases</a> ·
  <a href="#what-you-can-do-with-it">What you can do with it</a> ·
  <a href="#compile-a-file">Compile a file</a> ·
  <a href="#limits">Limits</a> ·
  <a href="#going-deeper">Documents</a>
</p>

## What it is

This repository builds the Swift 6.4.0 compiler for iOS and packages it as XCFrameworks. An app embeds the frameworks
and calls the compiler through a small C interface. The compiler runs inside the app's process and
writes arm64 Mach-O object files.

It is the compiler of the [Swift project](https://github.com/swiftlang/swift) with a list of
[patches](Patches/README.md). Some of them fix crashes and missing errors. Others remove what an iOS app
can't use, such as starting other processes.

The project is experimental. All releases so far are pre-releases, and their notes say what was tested.

## What you can do with it

- **Compile.** Turn Swift files into an arm64 object, with or without optimization. Errors and
  warnings come back as text.
- **Complete code.** Ask for the names that fit at a cursor. The result is ranked, and you can cancel
  a request while the person keeps typing.
- **Color and check a file.** Get the names in a file with their kinds, such as a type or a function,
  together with the errors and warnings. The compiler writes no object for this.
- **Use macros.** The macros of Swift, Observation, and Foundation are included, for example
  `@Observable` and `#Predicate`. You can add your own macros as frameworks of your app.

## Compile a file

Each [release](https://github.com/mozharovsky/swift-toolchain-ios/releases) has one ZIP archive for each
framework. A Swift package can use the archives as binary targets, and `SHA256SUMS.txt` has their
checksums. The frameworks are built for an iPhone with iOS 18 or later and for the iOS Simulator on
Apple silicon. Together they take about 94 MB on an iPhone.

The call takes the arguments of the Swift frontend:

```c
#include <stdio.h>
#include <SwiftCompilerBridge/SwiftCompilerBridge.h>

const char *arguments[] = {
    "-c", source, "-o", object,
    "-target", "arm64-apple-ios26.0",
    "-sdk", sdk, "-resource-dir", resources,
    "-module-cache-path", cache,
    "-module-name", "Example", "-parse-as-library",
};
int32_t count = sizeof(arguments) / sizeof(arguments[0]);

SwiftCompilerResult result = swift_compiler_frontend(count, arguments);
if (result.message != NULL) {
  fwrite(result.message, 1, result.messageLength, stderr);
}
swift_compiler_release(result.message);
```

If `exitCode` is zero, the object is at the path that you passed. Call the compiler from a background
thread, and keep the main queue free meanwhile, because macros use it.
[Compiler bridge](Docs/CompilerBridge.md) describes every function and what happens after a failure.

## Limits

- **You bring the modules.** The compiler needs the modules that a program imports, including Swift's
  standard library. The releases don't contain them.
- **It doesn't link or run programs.** You get an object file. iOS doesn't let an app run machine code
  that the app creates, so your app needs its own way to use the object.
- **It writes arm64 only.** The last release that writes WebAssembly is `v0.1.0-alpha.27`.
- **A crash of the compiler ends your app.** Ordinary errors in the code don't do that.

## Work on it

The checks of the repository need Swift 6.3 or later and [mise](https://mise.jdx.dev). They don't build
the compiler:

```sh
mise install --locked
mise run check
```

To build the compiler itself, you need a Mac with Apple silicon, Xcode, and the Swift release named in
`Toolchain.lock.json`. [Building](Docs/Building.md) has the steps.

| Folder | What you find there |
| --- | --- |
| `Sources/CompilerBridge` | The C interface and the code behind it |
| `Patches` | The changes to Swift, LLVM, and the macros, each with its reason |
| `CMake` | The build of the compiler and the packaging of a release |
| `Sources/ToolchainSupport`, `Tools` | The tool that checks sources, archives, and sizes |
| `Tests` | Tests of the interface, the patches, and the packages |

## Going deeper

- [Compiler bridge](Docs/CompilerBridge.md) describes the functions, threads, and failures.
- [Artifacts](Docs/Artifacts.md) describes what a release contains and how to read a crash report.
- [Building](Docs/Building.md) describes how to build and check the compiler.
- [Toolchain](Docs/Toolchain.md) describes what belongs to this repository and what to your app.
- [Contributing](CONTRIBUTING.md) and [Security](SECURITY.md) describe how to send a change or a report.

## License

The code of this repository uses the [Apache License 2.0](LICENSE). Swift, LLVM, and the other included
components keep their own licenses. [NOTICE](NOTICE) and the folder `Licenses` name them, and each
release includes the license texts for your app.
