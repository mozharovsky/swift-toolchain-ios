/// A protocol that permits noncopyable types.
protocol Maker: ~Copyable {
    /// Creates a value.
    init()
    /// The name of the type.
    static var name: String { get }
}

/// The number of values that ended.
nonisolated(unsafe) var ended = 0

/// A type whose values have one owner.
struct Ticket: ~Copyable, Maker {
    /// The name of the type.
    static let name = "Ticket"

    /// Counts the end of the value.
    deinit {
        ended += 1
    }
}

/// A copyable type that conforms to the same protocol.
struct Coin: Maker {
    /// The name of the type.
    static let name = "Coin"
}

/// A noncopyable type that conforms to a protocol of the standard library.
struct Token: ~Copyable, Equatable {
    /// Compares two tokens.
    static func == (_: borrowing Token, _: borrowing Token) -> Bool {
        true
    }
}

/// A class that lets its reader copy a value.
final class Storage<Value: Maker> {
    /// The value, which each read copies.
    var value = Value()
}

/// Copies a value into an array and replaces one value of a pair with the other.
func copy<Value: Maker>(_: Value.Type) {
    let value = Value()
    var pair = (Value(), Value())
    pair.0 = pair.1
    let storage = Storage<Value>()
    print([value, value, pair.0, pair.1, storage.value, storage.value].count)
}

/// Casts a type that the caller chooses.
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
