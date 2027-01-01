# Compiler bridge

`Sources/CompilerBridge/SwiftCompilerBridge.h` declares C ABI version 6. An embedding application
checks `swift_compiler_abi_version()` before calling the frontend, completion, or annotation. The
real backend uses Swift's `performFrontend`. Completion uses Swift's IDE inspection instance, and
annotation type-checks with a compiler instance and Swift's source entity walker, then runs Swift's
mandatory SIL diagnostic passes. It does not implement a replacement Swift parser or interpreter.

The frontend writes a Mach-O object for an arm64 Apple target, such as `arm64-apple-ios26.0`. It has
no backend for WebAssembly, and the bridge does not link programs.

Version 2 adds semantic completion, version 3 adds semantic annotation, and version 4 adds the
[options for Objective-C methods](#objective-c-methods). Version 5 adds the option for the
[references from a build](#references-from-a-build). Version 6 removes `swift_compiler_autolink` and
`swift_compiler_link`. The other operations and their result layout are unchanged.

The bridge links Swift's compiler implementation modules and initializes them once before entering
the frontend. This registers the AST and SIL classes, analyses, and optimization passes that the
upstream driver normally initializes. Frontend entry alone does not perform that registration.

## Ownership and execution

Argument arrays and their strings are borrowed until the synchronous operation returns. The caller
provides valid readable pointers and a trusted compilation recipe. Pointer-shape validation does not
make arbitrary arguments safe to expose to project code.

Every returned diagnostic allocation belongs to the caller. Release it once with
`swift_compiler_release`, including empty messages. `messageLength` excludes the terminating NUL and
preserves embedded NUL bytes. A null pointer can be released safely. Allocation failure returns no
message and marks the process's compiler session nonreusable.

Every compiler operation shares one mutex because the upstream libraries retain global state. This
includes completion, its reset, and annotation. Separate threads may call the bridge, but their
compiler operations execute in sequence. Consumers must not bypass that sequence by calling Swift
directly at the same time. When bundled macros are enabled, submit compiler work from a worker
queue and keep the main queue available. Macro callbacks synchronously enter the upstream server on
its required main actor. Blocking the main queue while waiting for another compiler call can prevent
those callbacks from completing.

A nonzero exit code can be an ordinary source or argument error. `canRunAgain` distinguishes a
reusable failure from an invalidated native session. After a nonreusable result, later
frontend, completion, and annotation calls fail before entering the backend. No API restores a
nonreusable session. `swift_compiler_reset_completion` only drops completion caches.

Fatal compiler failures can still terminate the process. The C++ boundary does not promise exception,
assertion, signal, or out-of-memory recovery. Frontend diagnostics are captured after compiler setup.
Early setup errors may also use standard error.

## Native profile

The iOS recipes select a restricted native profile. LLVM and Swift process entry points return
failures before spawning or replacing a process. Executable plugins and plugin search options
produce frontend diagnostics. LLVM rejects additional library loads while retaining symbol lookup
through its existing process handle.

LLVM mapped-memory allocation and protection reject `MF_EXEC` with an operation-not-permitted
error. Readable and writable data mappings retain their normal behavior. Instruction-cache
invalidation is a no-op in this profile. Bundled framework images still use the platform loader.

Macro selection uses explicit `-load-plugin-library` arguments or `-load-resolved-plugin`
arguments with an empty executable-server field. Both use `-in-process-plugin-server-path`.
Each library or in-process server path must resolve to a regular file at
`Name.framework/Name` directly inside the main bundle's private frameworks directory.
Executable plugins, external plugin servers, and plugin search directories are unavailable.
Applications keep additional macro implementations in that same bundled framework layout.

The compiler and library-plugin provider share a path validator in `SwiftCompilerBridge`.
It returns an owned canonical path, which the loader opens. A mutable alias therefore cannot
redirect that later open outside the bundle. The embedding application preserves its bundled
files throughout compiler use, and the loader validates the library format. The validator reads
bundle metadata without acquiring the compiler operation mutex, so main-actor macro callbacks
can use it while the frontend is running.

The native profile constrains these compiler entry points. Consumers still supply a trusted
recipe and enforce their own source, filesystem, and resource limits. The profile does not add
crash recovery or certify an application for distribution.

## Objective-C methods

The Objective-C runtime finds a method by its selector and compares no types. Swift can therefore
call a method with other parameters than the caller passes, and the program reads memory as the wrong
type. Two frontend arguments prevent this for the methods of a program. The bridge reads them itself
and removes them from the arguments of the compiler. Without them the bridge changes nothing.

`-bridge-check-objc-calls` makes the bridge report an error for two uses after a type check without
errors.

- A use of a member through `AnyObject` or `AnyObject.Type`, such as `object.count`. The object can
  have a member with the same selector and other types.
- A use of an optional protocol requirement that is asynchronous. Swift 6.4 accepts it, and SILGen
  then ends the process.

`-bridge-objc-selector-prefix=PREFIX` gives the methods of the program new selectors before SILGen.
With the prefix `app_`, the selector `tap:` becomes `app_`, 32 hexadecimal digits, and `_tap:`. The
digits are the first 128 bits of a SHA-256 hash of the method's Swift type. A framework that looks
for `tap:` finds no method, and neither does `Selector("tap:")` in the program. Methods with
different types never share a selector. `#selector`, calls, overrides, and protocols of the program
use the new selector.

A method keeps its selector in these cases.

- An imported module declares it, for example as the requirement of a delegate protocol or as the
  method that it overrides. The parameter and result types have to fit, except that one of them can
  be optional. A class can also inherit the method for a requirement of a protocol that it adopts.
- It is an accessor of an `@NSManaged` property.
- It is a class method that key-value observing finds by a property's name, such as
  `keyPathsForValuesAffectingTotal()`.

An imported method can implement a requirement of the program, as the one of `UILabel` does for
`text` when `UILabel` adopts the protocol. The requirement then keeps its selector, and a class of
the program that implements `text` needs the same one. Its superclass can have a hidden method with
that selector. If the class is below an imported class, and the method has no other reason to keep
the selector, the method gets the selector `app_kept_text`. The requirement and its callers keep
`text`.

The embedding application asks the runtime whether the imported class has a method with the old
selector. If it has none, the application writes the old selector in the class and in every selector
reference of the program. If it has one, the program must not run. Without this step, a call through
the protocol does not find the method.

A property keeps its name, so `#keyPath` and key paths do not change. Only its accessors have new
selectors. Key-value coding and observing look for accessors by the property's name, and observing
overrides the setter in a subclass of its own. The embedding application therefore gives such an
accessor a name that they find, in the class and in every selector reference of the program together.
If it only adds an accessor to the class, `value(forKey:)` works, but observers do not hear a change
that the program's own code makes.

With this argument, the bridge reports an error in these cases.

- The source declares a name that starts with the prefix.
- The source declares an `@NSManaged` method. It has no body, and the runtime chooses its types.
- An `@NSManaged` property is in an extension of an imported class. A hidden subclass of that class
  can have a property with the same name and another type.
- A method in an extension of an imported class would need the selector `app_kept_text`. Hidden
  subclasses of that class can load later, so the application cannot check them.
- Methods need one selector, and other modules of the program already gave them two.
- An optional requirement keeps its selector, for example because `UILabel` implements it with its
  own `text`. Another imported class, or a class below one, adopts the protocol without such a
  method. That class can have a hidden method with the selector and other types. The application
  cannot check it, because a mark such as `app_kept_text` needs a method. A requirement that an SDK
  protocol declares too is allowed.

The prefix starts with an ASCII letter or an underscore and contains only ASCII letters, digits, and
underscores. The bridge refuses any other prefix. The modules of one program need the same prefix.

The arguments are complete only for a program of one module. With several modules, two cases remain.

- Swift compares the new selectors of the modules, so it accepts two methods with one old selector.
  Without the argument, it refuses such a method if a superclass in another module has the selector,
  or if a protocol there does.
- A method loses its selector if only a class in another module adopts the imported protocol that
  declares it, and the Swift names differ. The framework then does not call the method.

The annotation reports the errors of both arguments for its input and no errors of the other files.
Completion ignores the arguments.

## Type sizes

A value needs less than 512 MiB, and an instance of a class needs less than 4 GiB. If a type with a
fixed layout is larger, the frontend reports an error. The error has a line only for an enum.

The compiler can need 5 bytes of memory for each byte of a type, and it keeps 3 of them until it
ends. A structure of 511 MiB takes 2.7 GB, and one of 64 MiB takes 350 MB. If your application has
less memory, pass `-type-size-limit` with a number of bytes to the frontend. The compiler then
reports an error for each type that has this size or more, also for a class. With
`-type-size-limit 67108864`, each type needs less than 64 MiB. The option does not limit all types
together.

An error of the option has the place of the type's declaration. An array, a tuple, and a type of a
library such as `Optional` have no declaration in the source. For them, the error has the place of a
variable with this type, or of the code that uses it. If the source has no such place, the error has
no line.

## Sizes of stack arguments

The machine code of a call does not say how many bytes of arguments it passes on the stack. A tool
that reads the object file can get this number from the compiler. If you pass
`-Xllvm -aarch64-emit-stack-argument-sizes` to the frontend, the object file has the section
`__LLVM,__stack_args`. The linker drops the section.

LLVM keeps its options until the process ends. After one compilation with this option, every later
compilation in the process writes the section, even if you do not pass the option again. For an
object file without the section, use a new process.

The section starts with its version. All numbers use little-endian byte order.

| Bytes | Contents |
| --- | --- |
| 4 | The version of this format, which is 1. |
| 4 | Zero. |

A record follows for each function that the compiler wrote. If the function has a call that an entry
cannot describe, it has no record. These are examples.

- The compiler does not know the calls in inline assembly. Only an empty text, `nop`, and Swift's
  marker for `objc_retainAutoreleaseReturnValue` count as free of calls.
- A call with pointer authentication has other code before its branch. This is also true for a call in
  place of a return if the function signs its return address. Code for `arm64` has neither.

| Bytes | Contents |
| --- | --- |
| 8 | The address of the function in the object file. |
| 4 | The length of the function's code in bytes. |
| 4 | The number of entries. |
| 8 for each entry | The distance from the start of the function to the call, and the size of its stack arguments. Each number has 4 bytes. |

The entries have the order of the calls in the function. A size is the exact number of bytes, so it
may not be a multiple of 8. The arguments start at the stack pointer. A branch out of the function in
place of a call and a return counts as a call.

Read the section with these rules.

- If a call is inside a record and has no entry, it passes no arguments on the stack.
- If an entry has the size `0xFFFFFFFF`, the size is unknown. The compiler writes this for a call
  that it adds late, and for the calls of code that it does not optimize.
- If a call is outside of all records, its size is unknown. This is true for each call of an object
  file without the section.

The relocations of the section are local, as those of `__LD,__compact_unwind`. A tool that reads the
object file does not need them.

## Deprecation warnings

A library can give an explanation in the message of a deprecation, and your application can show the
warning in its own way. The compiler omits such a warning in a declaration that is itself deprecated,
and `@diagnose` in the source can turn it off or make it an error.

If you pass `-always-warn-deprecated-prefix` with a text, the compiler warns at each use of a
declaration whose deprecation message starts with this text. The place of the use and `@diagnose` do
not change that. The option also covers a deprecated extension with its members and conformances, and a
deprecated default implementation that a type uses for a requirement. Other deprecations keep the
rules of Swift.

If a declaration has several deprecations, the compiler reports the one with the text. A deprecation
counts if the deployment target has the version that it names. With `-warn-soft-deprecated`, a
deprecation in a later version counts too.

The option changes nothing in code that can never run with the deployment target. This is a branch
that an availability check rules out, such as the `else` of `if #available(iOS 17, *)`, and a
declaration that is unavailable or obsoleted. The rules of Swift decide about the warning there. The
optimizer removes most of this code, but Objective-C can still call an unavailable method. If your
application must refuse a declaration, check the names in the object file too.

The compiler reports only uses that it checks. It reports nothing in these places.

- A branch of `#if` that is not compiled.
- A function body that the compiler skips because of an option.
- A type that the source uses without its name, such as the type of `value` in `let value = make()`.
- A pattern that matches an enum case, such as `case .page`.
- An override of a method, or a member that implements a requirement of a protocol.

An option of the compiler still applies to the warning. For example, `-suppress-warnings` removes it.

## Constant ranges

The initializer `ForEach.init(_:content:)` of SwiftUI reads its range only once. SwiftUI therefore
marks it with `@_semantics("swiftui.requires_constant_range")`, and the compiler warns about a call
such as `ForEach(0 ..< count)`. The warning needs no option, and it has no diagnostic group.

A bound is constant if it consists of literals and operators. Every name counts as a bound that can
change, even a constant. The warning has one of two messages.

- "non-constant range: argument must be an integer literal" has the place of an integer that can
  change.
- "non-constant range: not an integer range" has the place of any other expression, such as a
  variable of type `Range<Int>`.

## Completion

`swift_compiler_complete` lists the completions at a cursor for an editor. Its request names the
same trusted frontend arguments that a compile of the project uses, the input path that a borrowed
source buffer replaces, and the cursor as a UTF-8 byte offset on a character boundary. The bridge
rejects an offset inside a multibyte character. Identifier characters before the cursor become the
filter text, and completion runs at the start of that identifier, as in SourceKit-LSP.

The backend keeps one `IDEInspectionInstance` and one module result cache for the process, as
SourceKit does for a service. A request with the same arguments, path, and cache directory reuses
the type-checked context when the edit and the cursor stay inside one function or accessor body.
Any other request rebuilds the context. A request that names a cache directory keeps the
context-free results of each imported module on disk across launches. A different directory starts
a new context, and `swift_compiler_reset_completion` drops the context and the cache in memory.

Completion takes the same operation lock as the other entry points. A compile therefore delays a
completion, and a completion delays a compile. `swift_compiler_cancel_completion` takes the
caller's request identifier from any thread. It stops a running request at the compiler's next
cancellation check, or a waiting request as soon as it takes the lock. The bridge remembers the
most recent 64 identifiers cancelled before their request ran. Identifiers must stay unique for the
process so a later request is not cancelled by mistake.

Macro expansion during completion uses the same main-queue route as compilation, so a client
calls completion from a worker. A compiler crash during completion ends the process, as a crash
during compilation does.

### Result document

Every completion result carries an owned JSON document with `"schema": 1` and a `status` of
`success`, `failure`, or `cancelled`. The exit code is zero for success,
`SWIFT_COMPILER_COMPLETION_CANCELLED` for cancellation, and one for failure. A failure carries an
`error` string.

A successful document also carries these fields.

- `completionKind` names the syntactic position, such as `dotExpr`, `stmtOrExpr`, `callArg`, or
  `type`. A position after an at sign is an `attribute`, both before a declaration and before a type.
- `reusedContext` reports whether the cached type-checked context served the request.
- `filterText`, `replacementOffset`, and `replacementLength` describe the identifier prefix that an
  inserted item replaces, in UTF-8 bytes.
- `totalResults`, `matchedResults`, and `hiddenResults` count the compiler's results, those that
  matched the filter, and those left out of an unfiltered list.
- `items` lists at most the requested number of ranked results.
- `diagnostics` lists the first error messages of the type check, and `timingsMs` reports the setup,
  completion, and ranking time.

Each item carries `name`, `description`, `kind`, `type`, `sourceText`, `typeRelation`, `context`,
`module`, `brief`, and `notRecommended`. `sourceText` uses Xcode's placeholder syntax, such as
`<#T##label: Int##Int#>`. Ranking follows SourceKit's result groups, fuzzy matching, and semantic
context without popularity data. An unfiltered list leaves out results that are not recommended or
have an invalid type. A filtered list ranks them last unless they match exactly.

`description` writes parameters as their declaration does, as in `font(_ font: Font?)`. `name` holds
only the labels and the colons, as in `font(:)`. A C function whose parameters have no names, such
as `abs(_: Int32)`, has the name `abs()`.

An item carries `"unsafe": true` if strict memory safety reports a use of its declaration with the
item's arguments. No other item has this key. For example, `unsafeBitCast(_:to:)` and
`UnsafeRawPointer(bitPattern:)` have it, and a declaration with `@safe` does not. The key covers
neither the program's own values nor a conformance with `@unsafe`, so a use of an item without the
key can still be unsafe.

A filtered list puts exact matches first. An exact match compares the filter with the base name.
For example, `print` matches `print(_:separator:terminator:)` exactly. Recommended exact matches
precede the others. Between the exact matches and the results that are not recommended, a higher
score comes first, and the result groups order equal scores. The list keeps the requested number of
results from the top of that order.

The score adds the semantic context to the fuzzy match. A local name therefore precedes a global
name with a slightly closer match. A modifier or a declaration keyword that introduces no type, such
as `private` or `prefix`, scores as a declaration from an imported module. Other keywords keep
SourceKit's higher score. For example, `switch` and `struct` lead the SDK names on `s` at the top
level of `main.swift`. The compiler's flags for the cursor position then scale the score by the
factors of the `CompletionScoring` module in sourcekit-lsp. For example, `private` keeps three
quarters of its score in a function body. A function matches at least as well as its base name
alone. Its argument labels then don't rank it below a shorter keyword, such as `private` for `pri`.

## Annotation

`swift_compiler_annotate` lists the named references in a source file for an editor that colors
them. Its request names the same trusted frontend arguments that a compile of the project uses,
the input path that a borrowed source buffer replaces, and a request identifier. The other inputs
are parsed as secondary files, and only the primary input's function bodies are type-checked.

Every request builds a new compiler instance with the shared macro plugin registry and drops it
before returning. The cost therefore follows the size of the input and does not depend on earlier
requests. Annotation takes the operation lock and the macro rules of completion, and
`swift_compiler_cancel_completion` stops it the same way. Completions and annotations share one
identifier space. A cancelled type check leaves expressions unsolved, so the bridge returns the
cancelled status instead of partial references.

Some diagnostics come from SIL rather than from the type check. They include a missing return, a
`guard` body that falls through, use before initialization, unreachable code, infinite recursion,
static exclusivity violations, constant overflow and division by zero, and data-race regions under
strict concurrency. When the type check reports no errors, the request lowers the primary input to
SIL and runs Swift's mandatory diagnostic passes, as a compile does before optimization. A failed
type check skips this step, because SILGen requires an AST without errors.

SILGen and the passes have no cancellation checks of their own. The request checks before SILGen
and again before the passes. A cancellation during SILGen therefore takes effect when SILGen
finishes, and a request cancelled during the passes returns its complete result. SILGen also
type-checks some code on demand, such as synthesized `Equatable` and `Hashable` bodies and stored
properties of other inputs whose types come from their initial values. The request detaches the
compiler's cancellation flag before SILGen, so a cancellation cannot fail that code while it is
lowered.

The backend follows SourceKit's semantic annotator. It reports references to declarations and
leaves out implicit references, `self`, unavailable declarations, and the `nil` literal that a
pattern turns into `Optional.none`. A reference to an initializer through its type's name reports
the type. References inside macro expansions and references whose text does not start like an
identifier, such as operators and subscript brackets, are left out. Declarations themselves are not
references, so an editor colors declaration names from syntax.

### References from a build

A build has the same type-checked files as an annotation. With `-bridge-references-path=PATH`,
`swift_compiler_frontend` writes the references of every source file to a JSON file after the type
check, also if the program has errors. An application that only needs the names of a program can
read this file and save the second type check.

The document has `"schema": 1`, the `module` name, and `files`. Each entry has the `path` of a
source file from the arguments and its `references`. They have the format of an annotation, and
both operations collect them with the same function.

Find a file by its `path`, because the compiler puts the main file first. If the arguments have
primary files, the document lists only these. The compiler does not type-check the function bodies
in the other files.

If the type check does not run or the file cannot be written, no file exists, and the result of the
build does not change. An application then has to annotate the files. The bridge does not remove an
older file at this path before the build. It refuses the path `-`, because this path stands for the
standard output.

### Annotation document

Every annotation result carries an owned JSON document with `"schema": 1` and a `status` of
`success`, `failure`, or `cancelled`. The exit code is zero for success,
`SWIFT_COMPILER_COMPLETION_CANCELLED` for cancellation, and one for failure. A failure carries an
`error` string. Source errors still produce a successful document.

A successful document also carries these fields.

- `module` names the main module of the frontend arguments.
- `checkedSIL` reports whether the SIL diagnostic passes ran after a type check without errors.
- `references` lists the references in source order of the walk. Each carries `offset` and
  `length` in UTF-8 bytes, the referenced declaration's `kind` with the completion item kind
  names, its `module`, and `project`, which is true for declarations of the main module.
- `diagnostics` lists at most 100 errors and warnings of the type check, the
  [options for Objective-C methods](#objective-c-methods), and the SIL passes. Each carries
  `severity` and `message`. If the diagnostic belongs to the primary input, it also carries the
  UTF-8 `offset` or `macroOffset` of its location.
- `timingsMs` reports the setup, type-check, walk, and SIL time, and `objc` is the time of the
  options for Objective-C methods. The SIL time is zero when the passes did not run.

`offset` is the place of the diagnostic in the primary input. A `#sourceLocation` directive in the
input itself does not change it.

A macro expansion can also name a line of the primary input with a `#sourceLocation` directive. A
build reports a diagnostic after that directive at the named line, and `offset` is its place in the
line. When the column is past the end of the line, `offset` is the end of the line.

`macroOffset` is present when a build reports the diagnostic in the text of an expansion instead of
the primary input. It is the offset of the macro attribute or the macro expression in the primary
input. The compiler checks a copied expression in the input and again in the expansion, so the same
message can appear once with `offset` and once with `macroOffset`.

A diagnostic with `macroOffset` can also have `macroCode`. Its `offset` and `length` are the range of
the code that the macro can copy, in UTF-8 bytes. The code is the declaration with its attributes, or
the macro expression. When the same message also has an `offset` in this range, both belong to the
same source.

The module comparison decides `project`, because an embedding application can supply its SDK
modules through ordinary import paths, where the compiler treats them as user modules.

## Contract tests

The small CMake target links the real C ABI wrapper to an explicitly named test backend. It checks
C header linkage, argument validation, owned messages with embedded NUL bytes, ordinary error
recovery, shared serialization, and sticky invalidation. Its completion checks cover request
validation, cancellation before and during a run, the reset, and the poisoned session. Its
annotation checks cover request validation, forwarding, cancellation shared with completion, and
the poisoned session. The [annotation location check](Building.md#annotation-location-check) covers
the offsets of diagnostics with the real compiler, and the
[Objective-C method check](Building.md#objective-c-method-check) covers the two options. The
[build reference check](Building.md#build-reference-check) compares a build with annotations. A
separate target checks the completion ranking without a compiler.

`TOOLCHAIN_ENABLE_SANITIZERS` defaults to `OFF`. Setting it to `ON` instruments the bridge and
bundled-plugin host tests with ASan and UBSan. `mise run native-check` enables this option. The test
backend does not compile or interpret Swift. Its results are not compiler execution or
physical-device evidence.

The bundled-plugin tests exercise canonical paths and owned return buffers. They also change an
alias after validation and verify that the returned path still opens the original bundled file.
Separate upstream profile tests compile the patched process and memory implementations against
matching host LLVM support archives. Those tests execute on the build machine and do not establish
execution of the complete compiler on iPhone.

The production Swift target links `NativeBackend.cpp`, `CompletionBackend.cpp`,
`AnnotationBackend.cpp`, `ObjectiveCChecks.cpp`, `ObjectiveCNames.cpp`, `References.cpp`, and
`SemanticSupport.cpp`.
The test backend is never part of that target.
