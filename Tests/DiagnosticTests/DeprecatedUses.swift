// The check compiles this file once for each condition, with `-always-warn-deprecated-prefix` and
// the text `closed: `. The compiler must report a warning at each line with a comment that starts
// with this text, and no other one whose message starts with it. The deprecations whose message
// starts with `old: ` must look as in a build without the option.
//
// The option has no effect in code that can never run. If the type with the uses is unavailable or
// obsoleted, all diagnostics are therefore the same without the option. So are the ones at a line
// with the comment `never runs`.

// MARK: Closed declarations

/// The function of the check.
@available(*, deprecated, message: "closed: function")
func closedFunction() -> Int { 1 }

/// The function with a restriction that the compiler checks before a deprecation. It then reports
/// only the restriction.
@preconcurrency @available(*, noasync) @available(*, deprecated, message: "closed: wait")
func closedWait() {}

/// The function with two deprecations. Without the option, the compiler reports the other one.
@available(*, deprecated, message: "closed: second")
@available(*, deprecated, message: "other: first")
func closedTwice() {}

/// The function whose closed deprecation names a version. The other one has none.
@available(*, deprecated, message: "other: always")
@available(iOS, deprecated: 17, message: "closed: version")
func closedVersion() {}

/// The function with two deprecations for one platform.
@available(iOS, deprecated: 16, message: "other: iOS 16")
@available(iOS, deprecated: 17, message: "closed: platform")
func closedPlatform() {}

/// The function that a later version deprecates. The compiler reports it only with
/// `-warn-soft-deprecated`.
@available(iOS, deprecated: 100, message: "closed: later")
func closedLater() {}

/// The function that only another platform deprecates.
@available(macOS, deprecated: 10, message: "closed: another platform")
func openFunction() {}

/// The type of the check.
@available(*, deprecated, message: "closed: type")
struct ClosedShelf {}

/// The protocol of the check.
@available(*, deprecated, message: "closed: protocol")
protocol ClosedReader {}

/// The other name of a type.
@available(*, deprecated, message: "closed: alias")
typealias ClosedNumber = Int

/// The enum with closed cases.
enum Entry {
    /// The case without a deprecation.
    case empty

    /// The case of the check.
    @available(*, deprecated, message: "closed: case")
    case page(Int)
}

/// The type with closed members.
struct Shelf {
    /// The storage of the computed members.
    var count = 1

    /// The stored property of the check.
    @available(*, deprecated, message: "closed: property")
    var title = 2

    /// The property with closed accessors.
    var size: Int {
        @available(*, deprecated, message: "closed: getter")
        get { count }
        @available(*, deprecated, message: "closed: setter")
        set { count = newValue }
    }

    /// The property with an ordinary deprecation and a closed setter.
    @available(*, deprecated, message: "old: width")
    var width: Int {
        get { count }
        @available(*, deprecated, message: "closed: width")
        set { count = newValue }
    }

    /// The static property of the check.
    @available(*, deprecated, message: "closed: static property")
    static var shared: Int { 1 }

    /// Creates a value without a deprecation.
    init() {}

    /// The initializer of the check.
    @available(*, deprecated, message: "closed: initializer")
    init(closed count: Int) {
        self.count = count
    }

    /// The subscript of the check.
    @available(*, deprecated, message: "closed: subscript")
    subscript(index: Int) -> Int { count + index }

    /// The method of the check.
    @available(*, deprecated, message: "closed: method")
    func read() {}

    /// The operator of the check.
    @available(*, deprecated, message: "closed: operator")
    static func + (first: Shelf, _: Shelf) -> Shelf { first }
}

/// The extension whose members have no deprecation of their own.
@available(*, deprecated, message: "closed: extension")
extension Shelf {
    /// The method that the extension closes.
    func write() {}
}

/// The protocol whose conformance is closed.
protocol Named {}

/// The conformance of the check.
@available(*, deprecated, message: "closed: conformance")
extension Shelf: Named {}

/// The protocol whose requirement has a closed default implementation.
protocol Reader {
    /// The requirement that no type here implements.
    func open()
}

/// The extension with the default implementation.
extension Reader {
    /// The default implementation of the check.
    @available(*, deprecated, message: "closed: default implementation")
    func open() {}
}

/// The protocol whose requirement has a deprecation of its own.
protocol Writer {
    /// The requirement with an ordinary deprecation.
    @available(*, deprecated, message: "old: requirement")
    func save()
}

/// The extension with the default implementation of a deprecated requirement.
extension Writer {
    /// The default implementation of the check.
    @available(*, deprecated, message: "closed: deprecated requirement")
    func save() {}
}

/// The protocol whose default implementation is in a closed extension.
protocol Binder {
    /// The requirement that no type here implements.
    func bind()
}

/// The closed extension with the default implementation.
@available(*, deprecated, message: "closed: extension of a protocol")
extension Binder {
    /// The default implementation without a deprecation of its own.
    func bind() {}
}

// MARK: Ordinary deprecations

/// The function with an ordinary deprecation.
@available(*, deprecated, message: "old: function")
func oldFunction() -> Int { 1 }

/// The type with an ordinary deprecation.
@available(*, deprecated, message: "old: type")
struct OldShelf {}

/// The protocol whose default implementation has an ordinary deprecation.
protocol OldReader {
    /// The requirement that no type here implements.
    func close()
}

/// The extension with the default implementation.
extension OldReader {
    /// The default implementation with an ordinary deprecation.
    @available(*, deprecated, message: "old: default implementation")
    func close() {}
}

/// The function whose message has the text of the option, but not at its start.
@available(*, deprecated, message: "old: use closed: function")
func oldMessage() {}

// MARK: Uses

/// Takes a value with the closed conformance.
func name(_: some Named) {}

/// The type with the uses.
#if DEPRECATED || SOFT
    @available(*, deprecated)
#elseif UNAVAILABLE
    @available(*, unavailable)
#elseif OBSOLETED
    @available(iOS, obsoleted: 17)
#elseif IGNORED
    @diagnose(DeprecatedDeclaration, as: ignored)
#elseif WARNING
    @diagnose(DeprecatedDeclaration, as: warning)
#elseif ERROR
    @diagnose(DeprecatedDeclaration, as: error)
#endif
struct Uses: ClosedReader { // closed: protocol
    /// The use of a closed default implementation.
    struct ReaderAdopter: Reader {} // closed: default implementation

    /// The use of a default implementation for a deprecated requirement.
    struct WriterAdopter: Writer {} // closed: deprecated requirement

    /// The use of a default implementation in a closed extension.
    struct BinderAdopter: Binder {} // closed: extension of a protocol

    /// The use of a default implementation with an ordinary deprecation.
    struct OldAdopter: OldReader {}

    /// The use in an initial value.
    var start = closedFunction() // closed: function

    /// The use in the type of a property.
    var shelf: ClosedShelf? // closed: type

    /// The use in a default argument.
    func argument(_: Int = closedFunction()) {} // closed: function

    /// The use in a signature.
    func signature(_: ClosedShelf) {} // closed: type

    /// The uses of declarations outside of a type.
    func declarations() {
        print(closedFunction()) // closed: function
        closedTwice() // closed: second
        closedVersion() // closed: version
        closedPlatform() // closed: platform
        closedLater() // closed: later
        openFunction()
        print(closedImport()) // closed: import
        print(ClosedShelf.self) // closed: type
        print(ClosedNumber.self) // closed: alias
        print(oldFunction())
        print(OldShelf.self)
        oldMessage()
    }

    /// The uses of members.
    func members(_ shelf: inout Shelf) {
        print(Shelf(closed: 1)) // closed: initializer
        print(shelf.title) // closed: property
        print(shelf.size) // closed: getter
        shelf.size = 1 // closed: setter
        shelf.width = 1 // closed: width
        print(Shelf.shared) // closed: static property
        print(shelf[1]) // closed: subscript
        print(\Shelf.title) // closed: property
        shelf.read() // closed: method
        print(shelf + Shelf()) // closed: operator
        shelf.write() // closed: extension
        name(shelf) // closed: conformance
        print(shelf.width)
    }

    /// The use of an enum case. Swift does not check a pattern such as `case .page`.
    func cases() {
        print(Entry.page(1)) // closed: case
    }

    /// The uses in code with its own scope.
    func scopes() async {
        closedWait() // closed: wait
        let closure = { closedFunction() } // closed: function
        func nested() -> Int { closedFunction() } // closed: function
        defer { print(closedFunction()) } // closed: function
        print(closure(), nested(), "\(closedFunction())") // closed: function
        #if !REMOVED
            print(closedFunction()) // closed: function
        #endif
    }

    /// The uses in branches for a version that is later than the deployment target. They can run.
    func laterVersions(_ flag: Bool) {
        if #available(iOS 100, *) {
            print(closedFunction()) // closed: function
        } else {
            print(closedFunction()) // closed: function
        }
        if #unavailable(iOS 100) {
            print(closedFunction()) // closed: function
        }
        if #available(iOS 17, *), flag {
            print(closedFunction()) // closed: function
        } else {
            print(closedFunction()) // closed: function
        }
        guard #available(iOS 100, *) else {
            print(closedFunction()) // closed: function
            return
        }
        print(closedFunction()) // closed: function
    }

    /// The uses in branches for a version that is earlier than the deployment target.
    func earlierVersions() {
        if #available(iOS 17, *) {
            print(closedFunction()) // closed: function
        } else {
            print(closedFunction()) // never runs
            print(ClosedShelf.self) // never runs
            let closure = { closedFunction() } // never runs
            func nested() -> Int { closedFunction() } // never runs
            struct Adopter: Reader {} // never runs
            print(closure(), nested(), Adopter.self)
            name(Shelf()) // never runs
        }
        if #unavailable(iOS 17) {
            print(closedFunction()) // never runs
        }
        while #unavailable(iOS 17) {
            print(closedFunction()) // never runs
        }
        // The star stands for iOS, so the condition is always true.
        if #available(macOS 14, *) {
            print(closedFunction()) // closed: function
        } else {
            print(closedFunction()) // never runs
        }
        guard #available(iOS 17, *) else {
            print(closedFunction()) // never runs
            return
        }
        print(closedFunction()) // closed: function
    }

    /// The uses in a branch that the outer condition or the declaration rules out.
    @available(iOS 100, *)
    func nestedVersions() {
        print(closedFunction()) // closed: function
        if #unavailable(iOS 50) {
            print(closedFunction()) // never runs
        }
        guard #available(iOS 100, *) else {
            print(closedFunction()) // never runs
            return
        }
    }

    /// The uses in an unavailable method.
    @available(*, unavailable)
    func removed(_: ClosedShelf) { // never runs
        print(closedFunction()) // never runs
        print(ClosedShelf.self) // never runs
        closedTwice() // never runs
    }

    /// The uses in a method that is deprecated and obsoleted before the deployment target.
    @available(iOS, introduced: 13, deprecated: 15, obsoleted: 17)
    func replaced() {
        print(closedFunction()) // never runs
        func nested() { closedVersion() } // never runs
        nested()
    }

    /// The use in an unavailable type.
    @available(*, unavailable)
    struct RemovedAdopter: Reader, Writer {} // never runs
}
