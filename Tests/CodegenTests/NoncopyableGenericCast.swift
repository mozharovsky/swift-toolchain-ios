/// A protocol that permits noncopyable types.
protocol Maker: ~Copyable {
    /// Creates a value.
    init()
}

/// A noncopyable type.
struct Ticket: ~Copyable, Maker {
    /// Gives the type a destructor.
    deinit {
        print("ended")
    }
}

/// Casts a type that the caller chooses.
func maker<Value: ~Copyable>(of type: Value.Type) -> (any Maker.Type)? {
    type as? any Maker.Type
}

/// Copies a value.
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
