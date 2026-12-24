/// A protocol that permits noncopyable types. `any Named` still requires `Copyable`.
protocol Named: ~Copyable {
    /// Keeps the conformance in use after the cast.
    static var name: String { get }
}

/// A noncopyable type that the optimizer knows at the cast.
struct Ticket: ~Copyable, Named {
    /// The name of the type.
    static let name = "Ticket"
}

// A compiler without NoncopyableForcedCasts.patch ends with an assertion on this cast. The program
// has to trap instead.
// swiftlint:disable:next force_cast
print((Ticket.self as! any Named.Type).name)
