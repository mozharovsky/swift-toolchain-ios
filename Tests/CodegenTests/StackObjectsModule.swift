/// A superclass without a deinit.
open class PlainBase {
    /// The value that `read(_:)` returns.
    public final var number = 1

    /// Creates an object. A subclass in another module has to see the body, because an object
    /// escapes into a function that the optimizer does not know.
    @inlinable
    public init() {}
}

/// A superclass with a written deinit.
open class CountedBase {
    /// The number of objects that ended.
    public nonisolated(unsafe) static var ended = 0

    /// The value that `read(_:)` returns.
    public final var number = 1

    /// Creates an object, with a body that another module sees.
    @inlinable
    public init() {}

    /// Keeps the objects of a subclass in another module on the heap.
    deinit {
        CountedBase.ended += 1
    }
}
