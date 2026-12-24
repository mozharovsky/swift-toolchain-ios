/// A protocol that permits noncopyable types. `any Maker` still requires `Copyable`, and the casts
/// of this file have to respect that.
protocol Maker: ~Copyable {
    /// Creates a value for ``copy(_:)``.
    init()
    /// Shows that a cast found the right conformance.
    static var name: String { get }
}

/// The number of tickets that ended. It has to stay 0, because no cast of this file accepts one.
nonisolated(unsafe) var ended = 0

/// A noncopyable type whose cast the optimizer has to refuse.
struct Ticket: ~Copyable, Maker {
    /// The name of the type.
    static let name = "Ticket"

    /// Counts the end of the value.
    deinit {
        ended += 1
    }
}

/// A copyable type whose casts have to keep their result.
struct Coin: Maker {
    /// The name of the type.
    static let name = "Coin"
}

/// A noncopyable type for the cast to a protocol of the standard library.
struct Token: ~Copyable, Equatable {
    /// Compares two tokens.
    static func == (_: borrowing Token, _: borrowing Token) -> Bool {
        true
    }
}

/// A class that lets ``copy(_:)`` copy a value out of a property.
final class Storage<Value: Maker> {
    /// The value, which each read copies.
    var value = Value()
}

/// Copies values in several ways, which would end a ticket more than once.
func copy<Value: Maker>(_: Value.Type) {
    let value = Value()
    var pair = (Value(), Value())
    pair.0 = pair.1
    let storage = Storage<Value>()
    print([value, value, pair.0, pair.1, storage.value, storage.value].count)
}

/// Casts a type that the optimizer knows only after it specializes the function.
func maker<Value: ~Copyable>(of type: Value.Type) -> (any Maker.Type)? {
    type as? any Maker.Type
}

// A compiler without NoncopyableTypeCasts.patch accepts this cast or ends with an assertion. The
// copies then destroy one value twice.
if let type = Ticket.self as? any Maker.Type {
    copy(type)
    fatalError("The cast accepted a noncopyable type.")
}

if Token.self as? any Equatable.Type != nil {
    fatalError("The cast accepted a noncopyable type for a protocol of the standard library.")
}

precondition(ended == 0)
copy(Coin.self)
precondition((Coin.self as? any Maker.Type)?.name == "Coin")
precondition(maker(of: Coin.self)?.name == "Coin" && maker(of: Int.self) == nil)
// The patch for forced casts leaves the casts of copyable types as they were.
// swiftlint:disable:next force_cast
precondition((Coin.self as! any Maker.Type).name == "Coin")
