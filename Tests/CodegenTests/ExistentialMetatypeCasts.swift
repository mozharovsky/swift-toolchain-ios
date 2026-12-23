/// Casts `Int` to the metatype of a protocol that permits noncopyable types.
///
/// The existential metatype check compiles every function in this file. An unpatched compiler
/// crashes
/// on each cast.
public func hashableType() -> (any Hashable.Type)? {
    Int.self as? any Hashable.Type
}

/// Casts `Int` to the metatype of another such protocol, so the check does not depend on
/// `Hashable`.
public func equatableType() -> (any Equatable.Type)? {
    Int.self as? any Equatable.Type
}

/// Casts the type of its argument for the check of specialized code. The optimizer sees a concrete
/// type only after it specializes the function for its caller.
private func hashableType<Value>(of _: Value.Type) -> (any Hashable.Type)? {
    Value.self as? any Hashable.Type
}

/// Calls the generic function, so the optimizer specializes it for `Int`.
public func specializedType() -> (any Hashable.Type)? {
    hashableType(of: Int.self)
}

// The declarations below follow the example in swiftlang/swift#92897. The test of the upstream fix
// fails only in a compiler with internal assertions, so it cannot check a release build.

/// A protocol outside the standard library that permits noncopyable types. The check names the
/// module
/// so that `Copyable` comes before this protocol in the existential type.
public protocol Tagged: ~Copyable {
    /// The requirement that keeps the conformance in use until code generation.
    static var tag: Int { get }
}

/// The type that the check casts. It is copyable, so its metatype also needs the conformance to
/// `Copyable`.
public struct Item: Tagged {
    /// A value for ``tag(of:)`` to read through the witness table that the cast selects.
    public static var tag: Int {
        7
    }
}

/// Casts a type that is known only at run time, until the optimizer inlines the function.
private func dynamicCast<Result>(_ type: Any.Type, to _: Result.Type) -> Result? {
    type as? Result
}

/// Reads the tag through the existential metatype. If the optimizer inlined this call, it could
/// remove the metatype, and the check would pass with an unpatched compiler.
@inline(never) public func tag(of type: (any Tagged.Type)?) -> Int? {
    type?.tag
}

/// Gives the optimizer both types of the dynamic cast, which the crash requires.
public func itemTag() -> Int? {
    tag(of: dynamicCast(Item.self, to: (any Tagged.Type).self))
}
