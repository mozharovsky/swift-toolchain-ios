/// A protocol that permits noncopyable types. `any Maker` still requires `Copyable`.
protocol Maker: ~Copyable {
    /// Creates a value for ``copy(_:)``.
    init()
}

/// A noncopyable type that the cast never sees.
struct Ticket: ~Copyable, Maker {
    /// Gives the type a destructor.
    deinit {
        print("ended")
    }
}

/// Casts a type that only the runtime knows, because the function is never inlined.
@inline(never)
func maker(of type: any (Maker & ~Copyable).Type) -> (any Maker.Type)? {
    type as? any Maker.Type
}

/// Copies a value, which has to trap for a noncopyable type.
@inline(never)
func copy(_ type: any Maker.Type) {
    let value = type.init()
    print("copied", [value, value].count)
}

// The runtime has no check for noncopyable types, and no patch of the compiler can add one. The
// cast succeeds, and the program has to trap at the copy.
if let type = maker(of: Ticket.self) {
    copy(type)
} else {
    print("refused")
}
