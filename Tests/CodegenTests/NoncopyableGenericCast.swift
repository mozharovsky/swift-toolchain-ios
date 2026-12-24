/// A protocol that permits noncopyable types. `any Maker` still requires `Copyable`.
protocol Maker: ~Copyable {
    /// Creates a value for ``copy(_:)``.
    init()
}

/// A noncopyable type that the cast sees only after specialization.
struct Ticket: ~Copyable, Maker {
    /// Gives the type a destructor.
    deinit {
        print("ended")
    }
}

/// Casts a type that the caller chooses. The optimizer specializes the function for `Ticket`.
func maker<Value: ~Copyable>(of type: Value.Type) -> (any Maker.Type)? {
    type as? any Maker.Type
}

/// Copies a value, which has to trap for a noncopyable type.
func copy<Value: Maker>(_: Value.Type) {
    let value = Value()
    print("copied", [value, value].count)
}

// The optimizer specializes the function for `Ticket` and refuses the cast. Without optimization
// only the runtime decides. It accepts the type, and the program has to trap at the copy.
if let type = maker(of: Ticket.self) {
    copy(type)
} else {
    print("refused")
}
