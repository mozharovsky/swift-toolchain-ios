/// Casts `Int` to the metatype of a standard library protocol that permits noncopyable types.
public func hashableType() -> (any Hashable.Type)? {
    Int.self as? any Hashable.Type
}

/// Casts `Int` to the metatype of another such protocol.
public func equatableType() -> (any Equatable.Type)? {
    Int.self as? any Equatable.Type
}

/// Casts the type of its argument. The optimizer sees a concrete type only after it specializes the
/// function for its caller.
private func hashableType<Value>(of _: Value.Type) -> (any Hashable.Type)? {
    Value.self as? any Hashable.Type
}

/// Calls the generic function once.
public func specializedType() -> (any Hashable.Type)? {
    hashableType(of: Int.self)
}

// The declarations below follow the example in swiftlang/swift#92897. The test of the upstream fix
// fails only in a compiler with internal assertions, so it cannot check a release build.

/// A protocol that permits noncopyable types.
public protocol Tagged: ~Copyable {
    /// The requirement that keeps the conformance in use until code generation.
    static var tag: Int { get }
}

/// A copyable type that conforms to the protocol.
public struct Item: Tagged {
    /// The tag of the type.
    public static var tag: Int {
        7
    }
}

/// Casts a type that is known only at run time.
private func dynamicCast<Result>(_ type: Any.Type, to _: Result.Type) -> Result? {
    type as? Result
}

/// Reads the tag through the existential metatype.
@inline(never) public func tag(of type: (any Tagged.Type)?) -> Int? {
    type?.tag
}

/// Inlines the dynamic cast, so the optimizer sees both types.
public func itemTag() -> Int? {
    tag(of: dynamicCast(Item.self, to: (any Tagged.Type).self))
}
