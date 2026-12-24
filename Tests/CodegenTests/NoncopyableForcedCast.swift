/// A protocol that permits noncopyable types.
protocol Named: ~Copyable {
    /// The name of the type.
    static var name: String { get }
}

/// A noncopyable type.
struct Ticket: ~Copyable, Named {
    /// The name of the type.
    static let name = "Ticket"
}

// A compiler without NoncopyableForcedCasts.patch ends with an assertion on this cast. The program
// has to trap instead.
// swiftlint:disable:next force_cast
print((Ticket.self as! any Named.Type).name)
