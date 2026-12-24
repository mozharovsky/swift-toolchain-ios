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

/// Casts a type that only the runtime knows.
@inline(never)
func maker(of type: any (Maker & ~Copyable).Type) -> (any Maker.Type)? {
    type as? any Maker.Type
}

/// Copies a value.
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
