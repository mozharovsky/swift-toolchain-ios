/// A protocol with the role of SwiftUI's `View`.
protocol Shape {}

/// A shape.
struct Circle: Shape {}

/// Two values that are a shape only if both of them are shapes.
struct Pair<First, Second> {}

/// The condition that a statement without a shape breaks.
extension Pair: Shape where First: Shape, Second: Shape {}

/// A builder that accepts any value, as SwiftUI's `ContentBuilder` does.
@resultBuilder enum ShapeBuilder {
    /// Returns the only value of a closure.
    static func buildBlock<Value>(_ value: Value) -> Value {
        value
    }

    /// Returns a pair that is a shape only under a condition.
    static func buildBlock<First, Second>(_: First, _: Second) -> Pair<First, Second> {
        Pair()
    }
}

/// A builder whose result is a tuple, a type without a declaration.
@resultBuilder enum TupleBuilder {
    /// Returns a tuple whose first element is a shape only under a condition.
    static func buildBlock<First, Second>(
        _: First, _: Second,
    ) -> (Pair<First, Second>, Circle) {
        (Pair(), Circle())
    }
}

/// A builder whose result is a function, another type without a declaration.
@resultBuilder enum FunctionBuilder {
    /// Returns a function whose result is a shape only under a condition.
    static func buildBlock<First, Second>(
        _: First, _: Second,
    ) -> () -> Pair<First, Second> {
        { Pair() }
    }
}

/// Returns no shape.
func log() {}

/// Takes a closure whose result is one shape.
func draw(@ShapeBuilder _: () -> any Shape) -> Int {
    1
}

/// Takes a closure whose result can be absent.
func drawOptional(@ShapeBuilder _: () -> (any Shape)?) -> Int {
    1
}

/// Takes a closure whose result is a tuple.
func drawTuple(@TupleBuilder _: () -> (any Shape, any Shape)) -> Int {
    1
}

/// Takes a closure whose result is a function.
func drawFunction(@FunctionBuilder _: () -> () -> any Shape) -> Int {
    1
}

/// A macro with the shape of SwiftUI's `#Preview`. Its implementation does not exist, and the
/// compiler looks for it only after it has checked the closure.
@freestanding(declaration)
macro Preview(@ShapeBuilder body: () -> any Shape) = #externalMacro(module: "None", type: "None")

/// An attached macro with the same closure.
@attached(peer)
macro Sketch(@ShapeBuilder body: () -> any Shape) = #externalMacro(module: "None", type: "None")

#Preview {
    log() // error
    Circle()
}

/// A declaration with an attached macro.
@Sketch(body: {
    log() // error
    Circle()
})
struct Sketched {}

/// Properties whose initial values have closures.
struct Drawing {
    /// The expected type is a protocol.
    let single = draw {
        log() // error
        Circle()
    }

    /// The expected type is an optional.
    let optional = drawOptional {
        log() // error
        Circle()
    }

    /// The expected type is a tuple.
    let tuple = drawTuple {
        log() // error
        Circle()
    }

    /// The expected type is a function.
    let function = drawFunction {
        log() // error
        Circle()
    }
}

/// Closures in the members of an extension.
extension Drawing {
    /// A default argument with a closure.
    func add(
        _: Int = draw {
            log() // error
            Circle()
        },
    ) {}

    #Preview {
        log() // error
        Circle()
    }
}

/// A closure in a function, where even an unpatched compiler finds a declaration.
func drawing() -> Int {
    draw {
        log() // error
        Circle()
    }
}
