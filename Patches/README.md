# Compiler patches

`DisableImmediateExecution.patch` applies to Swift commit
`b8189d766d86ad7fc8106787d6ce9e402f38dd72`. It makes immediate native execution an optional frontend
build dependency. The iOS profile disables that option while retaining parsing, type checking,
optimization, object emission, and macro infrastructure.

The upstream default remains enabled. A disabled build reports a compiler diagnostic for immediate
execution. This patch does not establish that every unused process or dynamic-loading path has been
removed from the resulting library. Those paths need a separate artifact audit.

The producer applies contextual hunks without fuzz to the checksum-pinned source archive after
extraction. A changed patch receives a
different source identity so it cannot silently reuse an earlier patched tree. Swift's license and
Runtime Library Exception are retained in `Licenses/Swift.txt`.

`MainActorMacroEntry.patch` renames the C entry of the same pinned Swift source. The producer applies
it only to a copied macro-server file in the macro build directory. The native adapter exports the
original name and invokes the upstream handler on its required main actor. Compiler sources and
compiler output identities remain independent of this macro-only patch.

`AppleFileSystemMetadata.patch` applies to LLVM commit
`903b9faaae5c43ecc9b7e33f8db9c94c7429374a`. The iOS profile attaches a small adapter that reads
path locality through CoreFoundation resource metadata. Descriptor queries request only volume
mount flags and remain valid after unlinking the file. Other LLVM platforms retain their existing
implementation. Disk-capacity queries remain in LLVM's cache-pruning path.

The adapter is covered by native contract tests and linked only when the profile selects it.
Its source, configuration hook, and patch participate in the native cache identity. A changed
filesystem profile cannot reuse the earlier native receipt. LLVM's license and exception are
retained in `Licenses/LLVM.txt`.

`RestrictedLLVMNativeProfile.patch` applies to the same pinned LLVM revision. The iOS profile
defines `SWIFT_TOOLCHAIN_RESTRICTED_NATIVE`, which selects local failures for process execution
and waiting. Mapped-memory allocation and protection reject executable flags, and instruction-cache
invalidation becomes a no-op. LLVM can inspect its existing process handle but cannot open
additional libraries through its generic loader. Host tool builds retain their normal profile.

`RestrictedSwiftNativeProfile.patch` applies to the pinned Swift revision. It rejects process
entry points and executable plugins before resources are created. The frontend accepts explicit
bundled library paths for its macro implementations and in-process server. Resolved-plugin
arguments retain their module names and require an empty executable-server field. Other plugin
search forms produce diagnostics. The dynamic loader uses the canonical path returned by the
producer's shared bundled-plugin validator.

`TupleArgumentLabels.patch` applies to the same Swift revision. It changes `CSSimplify.cpp` so that
swapped labels in a tuple argument no longer crash the type checker. For example, the call
`add((b: 1, a: 2))` crashes the unpatched compiler if `add` declares `a` before `b`. The patched
compiler reports that the function expects separate arguments. Swift tracks the crash in
swiftlang/swift#87792. Remove the patch when the pinned revision contains a fix.

`ExistentialMetatypeConformances.patch` applies to the same Swift revision. It backports the fix for
swiftlang/swift#92897 from swiftlang/swift#92955. The optimizer replaces a cast such as
`Int.self as? any Hashable.Type` with an instruction that lists the conformances of the type. The
unpatched optimizer lists only the conformance to `Hashable`. That protocol permits noncopyable
types, so `any Hashable` also requires `Copyable`, and the compiler crashes on the missing
conformance. The patched optimizer lists the conformance to every protocol of the existential type.
Remove the patch when the pinned revision contains the fix.

`NoncopyableTypeCasts.patch` applies to the same Swift revision. It changes how the optimizer decides
a cast to a copyable existential type or its metatype, such as `Ticket.self as? any Maker.Type` for
a noncopyable `Ticket`. The unpatched optimizer accepts the cast if `Maker` permits noncopyable
types. Generic code then copies the value and destroys it twice. The patch combines the changes of
swiftlang/swift#92719 and swiftlang/swift#94854 to `DynamicCasts.cpp`. Remove each part when the
pinned revision contains it.

`NoncopyableForcedCasts.patch` applies to the result of `ExistentialMetatypeConformances.patch`. The
optimizer ends with an assertion on `Ticket.self as! any Maker.Type`, because the type has no
conformance to `Copyable`. The patch keeps the cast, and the program traps there. It has no
counterpart in Swift. Remove it when the optimizer of the pinned revision checks the conformances.

The two patches do not cover a cast that only the runtime decides. The type then comes from an
existential metatype, or from a generic parameter in code without optimization. Swift's runtime
never checks `Copyable`, and on iOS it is part of the system. Such a cast succeeds, and the program
traps when it copies the value. The
[existential metatype check](../Docs/Building.md#existential-metatype-check) has a program for each
case. The optimizer can also remove the copy, and the program then runs with one value.

`InlinedCallFiles.patch` applies to the same Swift revision. It changes `IRGenDebugInfo.cpp`, which
records where the compiler inlined a call. The unpatched compiler combines the line of the call with
the file of the function that contains it. The two files differ after a `#sourceLocation` directive,
for example in the observers that `@Observable` moves. A debugger then looks for the line in the
wrong file. The patched compiler names the file of the call, as it does for every other instruction.

Functions that the compiler generates can also contain inlined calls. If such a function has code
from the source, for example top-level code with `await`, its calls now have the file of that code. A
thunk still has no file. The patch has no counterpart in Swift. Remove it when `createInlinedAt` of
the pinned revision uses the file of the call.

`ObjectiveCAsyncThunks.patch` applies to the same Swift revision. It backports the change to
`SILGenBridging.cpp` from swiftlang/swift#92901. Objective-C calls an `async` method through a thunk.
With `NonisolatedNonsendingByDefault`, such a method runs on the actor of its caller by default. The
unpatched compiler then applies the convention of each parameter to the next one. It crashes on
parameters such as `Date`, `URL`, or `Any`, and on `consuming` parameters. A method for a delegate
protocol crashes it without the `@objc` attribute too. Remove the patch when the pinned revision
contains the change.

The patch does not change where the method runs. A call from Objective-C has no actor, so the method
then runs on none.

`ResultBuilderClosureErrors.patch` applies to the same Swift revision. It changes `CSDiagnostics.cpp`,
which writes the errors of the type checker. SwiftUI's builder accepts any value, and the result is a
view only if every value is one. A statement such as `print("x")` breaks this condition. If the
closure belongs to a `#Preview` at file scope or to the initial value of a property, the unpatched
compiler finds no declaration around it and crashes. The patched compiler reports the error at the
statement.

Swift has no such change. Its tests record the crash in
`validation-test/crashers/Sema/RequirementFailure-getDeclRef-159eb9.swift`. Remove the patch when the
pinned revision has that file in `crashers_fixed`.

`IndirectGuaranteedArguments.patch` applies to the same Swift revision. It changes `ARCAnalysis.cpp`,
which tells the optimizer whether a call needs an object alive. A generic function that the compiler
does not specialize takes its argument by address. If the call also releases the last other reference
to the argument, the unpatched compiler can end the argument during the call. For example,
`copy.insert(contentsOf: text, at: copy.startIndex)` can insert zero bytes if `copy` is a copy of
`text`. The patched compiler keeps every such argument alive until the call returns.

The patch corrects only programs that the packaged compiler builds. Remove it when the pinned
revision has the change or no longer has the pass `ARCSequenceOpts`.

`ObjectiveCGenericCasts.patch` applies to the same Swift revision. It changes `DynamicCasts.cpp`,
which tells the optimizer whether a cast always succeeds. An object of a generic Objective-C class
does not know its type arguments, so a cast from `NSCache<NSString, Note>` to
`NSCache<NSString, Count>` always succeeds. The unpatched compiler removes it. The patched compiler
keeps the call of the Swift runtime, so an application that runs the program can check the cast.

A cast of an array with `as!` keeps only a call that compares the element types. The runtime has one
type for all arguments of a class, so an application has to treat every such call as unchecked. A cast
between equal types can still disappear.

The patch does not correct a mistake of Swift. Its tests require that these casts disappear. Keep the
patch as long as an application needs the calls.

`ReferenceStorageComparison.patch` applies to the same Swift revision. It changes `CSRanking.cpp`,
where the type checker compares members with the same name. The unpatched compiler ends the process if
both members are `weak` or `unowned` and their types differ. Two programs show this. One reads
`delegate` of an `AnyObject`, and the other has a subclass that declares an inherited `weak` property
again with another type. The patched compiler reports ordinary errors, such as an ambiguous use.

Swift's pull request 95854 proposes this change. Remove the patch when the comparison in the pinned
revision uses the types without their storage.

`CompletionResults.patch` applies to the same Swift revision and changes the completion library.
Swift's completion results do not say whether a declaration is unsafe. The patch adds this fact to
each result and to the module cache on disk. It follows the rules of `TypeCheckUnsafe.cpp`. A
declaration with `@unsafe` is unsafe, and one with `@safe` is not. Any other declaration is unsafe if
its type, or the type that declares it, is unsafe. For an initializer, the type that it creates
counts too, because an extension of a protocol can declare it. A call of a function outside a type
can leave out an argument whose default value is `nil`. Swift does not report the type of this
argument, and the result does not count it either. The patched cache has a version number that Swift
does not use, so neither compiler reads the entries of the other.

The patch also removes a colon from the filter name of a parameter without any name. The bridge asks
Swift for the names of parameters without a label, and Swift marks them as annotations. The filter
name does not depend on annotations except for this colon.

Swift has no such change. Remove the patch when the completion results of the pinned revision carry
the safety of a declaration and their filter names have no such colon.

`MissingMemberErrors.patch` applies to the same Swift revision and changes `CSSimplify.cpp`. After an
expression fails to type-check, the solver runs again and gives a missing member an unknown type,
which Swift calls a hole. In Swift 6.4, four uses of such a member leave the solver without a
solution, and the compiler reports "failed to produce diagnostic for expression" instead of the
missing member.

- For a member before `?.`, as in `book.missing?.count`, the patch turns the type inside the optional
  value into a hole at once. Swift's pull request 95672 repairs this case with another rule for
  optional values. The solver follows that rule for valid expressions too and takes more steps for
  some of them, so the patch does not use it.
- For an implicitly unwrapped argument of a missing function, the solver accepts the hole. This is
  Swift's pull request 94462.
- For an argument with `!` whose value has several declarations, the solver accepts the hole too.
  Swift's pull request 95856 proposes this change.
- For the initial value of a property with a wrapper, as in `@Published var store = Store.missing`,
  the solver accepts that the wrapper's type is equal to the hole. If the value is an unknown name or
  a constant whose declaration has an error, the unpatched compiler reports that error and adds the
  useless one. Swift's issue 94396 describes this case.

Swift 6.3 reported these errors. Remove the patch when the pinned revision reports them again.

`TypeSizeLimits.patch` applies to the same Swift revision. It backports two commits that let the
compiler report an error for a type that is too large. Swift's pull request 91858 by Dario Rexin and
its pull request 93694 by Hiroshi Yamauchi contain them. A value needs less than 512 MiB, because the
compiler counts its bits in 32 bits. An instance of a class needs less than 4 GiB, because its
metadata has 32 bits for the size. The unpatched compiler reports no error for a larger type. Its code
is then wrong, or the compiler ends.

Both limits hold for types with a fixed layout. Remove the patch when the pinned revision contains both
commits. The branch `release/6.5.x` contains them.

`TypeSizeLimitOption.patch` applies to the result of `TypeSizeLimits.patch`. It adds the frontend
option `-type-size-limit`. The compiler then reports an error for each type with this number of bytes
or more. The compiler keeps one bit for each bit of a type and copies these bits up to four times. For
a structure of 511 MiB, it needs 2.7 GB of memory. An application that embeds the compiler can set a
limit that fits its memory. The patch also searches the source for the place of the error. Without the
option, the patch changes only the message for a tuple, which now has the type.

Swift has no such option. Keep the patch as long as an application passes it.

`AlwaysWarnDeprecated.patch` applies to the result of `TypeSizeLimitOption.patch`. It adds the
frontend option `-always-warn-deprecated-prefix`. The compiler then warns at each use of a declaration
whose deprecation message starts with the text of the option. Swift omits the warning in a deprecated
declaration and lets `@diagnose` turn it off. An application that shows its own error for such a
message needs the warning in each case. Without the option, nothing changes. The option also changes
nothing in code that can never run with the deployment target, because a program with old code there
can work.

The compiler warns only at uses that Swift checks. For example, it reports no override and no pattern
that matches an enum case. `-suppress-warnings` still removes the warning.
[Deprecation warnings](../Docs/CompilerBridge.md#deprecation-warnings) lists all limits.

The warning stays in the group `DeprecatedDeclaration`, so its text is the same as before. Swift has no
such option. Keep the patch as long as an application passes it.

`ConstantRangeWarnings.patch` applies to the same Swift revision. It adds the warning for a range
that can change to `ConstantnessSemaDiagnostics.cpp`, which already checks the arguments of `os_log`
and the orderings of atomic operations. SwiftUI marks the initializers that need a constant range
with `@_semantics("swiftui.requires_constant_range")`. The compiler of Xcode reads this attribute.
Swift's open sources ignore it, so an application that compiles SwiftUI programs gets no warning.

The patch follows the behavior of Xcode 27.2. A marked function can take several ranges, and the
compiler checks each parameter whose type has the name `Range` or `ClosedRange`. If the function
passes such a parameter to another marked function, the range counts as constant there. So does the
result of a function with `@_semantics("constant_evaluable")`.

The warnings differ from those of Xcode in one case. If the source only names a method or an
initializer, as in `let run = printer.run`, Xcode adds a warning without a place. The patched compiler
reports nothing there. Remove the patch when the pinned revision has the warning.

`TernaryFunctionErrors.patch` applies to the same Swift revision and changes `ConstraintSystem.cpp`.
In Swift 6 mode, the name of a function is `@Sendable`. In `isActive ? open : nil`, the type of the
expression can then be `(@Sendable () -> Void)?` or the type that the context expects, such as
`(() -> Void)?`. The solver finds a solution for each type and cannot choose, and the compiler reports
"failed to produce diagnostic for expression". Swift's issue 78113 describes this case.

If the expression is in the content of `ScrollView`, `TabView`, or `WindowGroup`, the compiler reports
"ambiguous use of 'init'" instead, because these types have several initializers for the same content.
The solver prefers one of them, so the patch compares only the solutions with that initializer.

The patch reports an error at the question mark. The error has one of two texts.

- "write '{ open() }' instead of 'open'" has a fix-it if the closure only calls the function. If the
  source names a variable or a member of another value, as in `store.move`, the closure reads that
  value later than the name does. The error then has no fix-it. If the expression names several
  functions, each of them has to become a closure.
- "use 'if' and 'else'" stands where a closure does not help. A closure in `?:` is not `@Sendable` and
  has no global actor, so it does not fit a context such as `(@MainActor () -> Void)?`. The error also
  has this text if a closure cannot call the function. For example, the function is variadic, or it
  belongs to the main actor and the closure does not. If the program has another mistake, the compiler
  names it once `if` and `else` replace the expression.

The program does not compile with or without the patch. Swift's main branch accepts these expressions
with `-solver-enable-promote-supertypes`, which is off by default. Remove the patch when the pinned
revision accepts them.

`NumberConversionErrors.patch` applies to the same Swift revision and changes `CSDiagnostics.cpp`,
`CSFix.cpp`, and `ConstraintSystem.cpp`. A function can have one form for integers and one for
floating-point numbers, as `CGPoint`, `CGSize`, and `CGRect` do. If a call mixes the two, Swift 6.4
reports "no exact matches in call to initializer" or asks to convert the floating-point number to an
integer, which drops the fraction.

The patch looks for another overload with the same name that accepts every argument after
conversions from integers. If there is one, the compiler reports each integer that needs a conversion
with "cannot convert value of type 'Int' to expected argument type 'CGFloat'" and a fix-it. If
several overloads qualify, the patch takes the one with the most arguments of the exact type.

- An argument can be a calculation with `+`, `-`, `*`, `/`, or `%`. If the calculation mixes number
  types, as in `width + count`, the error stays as it was.
- `Float` does not convert to `CGFloat` without an expression, so a call with a `Float` argument
  keeps its error.
- A generic or unavailable overload does not count. If the rest of the expression uses the result, an
  overload with another result type counts only if the context expects that type.
- If an argument calls a generic function, as in `max(width, 10)`, the error can still ask for
  `Int(width)`.

The program does not compile with or without the patch. Swift's main branch had the same errors on
31 December 2026. Remove the patch when the pinned revision names the integer.

`StackArgumentSizes.patch` applies to the same LLVM revision as `AppleFileSystemMetadata.patch`. It adds
the option `-aarch64-emit-stack-argument-sizes`, which writes the size of the stack arguments of each
call into a section of a Mach-O file for arm64.
[Sizes of stack arguments](../Docs/CompilerBridge.md#sizes-of-stack-arguments) describes the section.

`LowerCall` in `AArch64ISelLowering.cpp` computes the size from the types of the arguments and puts it
on the call as `PCSections` metadata. `AArch64AsmPrinter.cpp` writes the section. The metadata stays on
the instruction when LLVM moves or copies the call, and the stores of the arguments have no effect on
it.

`MachineInstr::isIdenticalTo` compares the metadata of two calls. Without this comparison, LLVM merges
the calls in `if short { printf(format, a) } else { printf(format, a, b) }`, and the section has one
size for both.

LLVM does not see a call in inline assembly. Assembly can have a call in many forms, such as
`.inst 0xd63f0000`, so the patch does not search for one. It knows the three texts that Swift writes
itself. A function with any other inline assembly gets no record, and the sizes of all its calls are
unknown. The same is true for a function with a call that becomes more than one instruction, such as a
call with pointer authentication.

The option is off by default, and the patch then changes no code. Remove the patch when LLVM can write
these sizes.

`StackObjects.patch` applies to the same Swift revision as `NumberConversionErrors.patch` and changes
the pass in `StackPromotion.swift`. The pass puts an object on the stack if it finds no reference that
outlives the function.

A program cannot keep an object without a reference to it. With the patch, an object can be on the stack
only if no class in its chain has a written `deinit`. The chain is the class of the object with all its
superclasses, also those from other modules. An empty `deinit {}` counts as written.

- The classes of the standard library are an exception. The storage of an array has a written `deinit`
  there, and arrays need their storage on the stack.
- An object in a property of another object counts by its own class.
- A program that creates many objects with a written `deinit` in a loop takes more time, because each
  of them is on the heap.

The patch has no counterpart in Swift. Remove it when the pinned revision keeps these objects off the
stack.

`BundledMacroLibraries.patch` applies to SwiftSyntax commit
`050f1a346fbbac0ca2cfb15a95274f7bd1cf0ccf`. Macro preparation applies it to a copied
`LibraryPluginProvider.swift` file. The provider calls the same validator through a private C module
and opens its returned canonical path. This keeps plugin messages subject to the compiler's path
policy. The provider also handles an absent loader-error string without a forced unwrap.

`ObservationSourcePaths.patch` applies to Swift commit
`b8189d766d86ad7fc8106787d6ce9e402f38dd72`. Macro preparation applies it to a copied
`ObservableMacro.swift` file. `@Observable` moves the observers of a property into its expansion,
inside a `#sourceLocation` directive with their original location. The upstream macro names the file
by its module and file name there, such as `Main/Model.swift`. An error in `didSet` then has no path
that exists, and files with the same name in different folders look the same.

The patch names the path that the compiler received. The directive accepts no escape sequence and no
raw string literal. If the path contains a quotation mark or a backslash, the patched macro keeps
the upstream name.

The patch also keeps the lines of the observers. The directive gives the line of the first statement,
and the compiler counts every other line from there. The upstream macro moves the code away from
these lines in two ways. It formats its expansion, which breaks `guard count > 0 else { return }`
into three lines, and it copies the comments and blank lines before the first statement. The patched
macro does not format its expansion and leaves these comments and blank lines out. It puts spaces
before the first statement, so errors there also have the right column.

The patch has no counterpart in Swift. Remove it when the macro of the pinned revision names the path
and keeps the lines and columns.

`PredicateStringComparisons.patch` applies to swift-foundation commit
`3b9d8f42b7923a7c1ae9ce20f3b05d1facac334e`. Macro preparation applies it to a copied
`PredicateMacro.swift` file. Apple's predicate macro accepts `localizedStandardContains(_:)`,
`localizedCompare(_:)`, and `caseInsensitiveCompare(_:)`, and the open-source configuration rejects
them. Open-source Foundation has no expression types for these comparisons.

The patch accepts the three calls in the open-source configuration and keeps Apple's suggestions
for related calls. Their expansions call unqualified `PredicateExpressions` builders, while other
builders keep the `FoundationEssentials` qualifier. A library that the program imports can declare
those builders with the expression types of Apple's Foundation. Without such a library, type
checking reports the missing builder.

`FoundationMacroTarget.patch` applies to the result of `PredicateStringComparisons.patch`.
swift-foundation selects the module name of its expansions when the plugin is compiled. A plugin can
serve a compiler for WebAssembly and one for iOS, so the patch selects the name from the build configuration
that the compiler passes to each expansion. It selects `FoundationEssentials` for `wasm32` and
`Foundation` for every other target.

For `Foundation`, the string comparisons get the qualifier too, because Apple's module declares
their builders, and a predicate can call `evaluate` on another predicate. Expansions for `wasm32`
stay the same.

Both native restriction patches participate in source and native-cache identities. The bundled
macro patch and the patches of the Observation and Foundation macros participate in the macro cache
identity. Archive validation checks the resulting native imports independently of these source
records. Runtime profile tests use the patched upstream implementations, and bundled-path tests cover
symlink redirection and return ownership.
