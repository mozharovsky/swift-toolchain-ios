// The functions only need a type, so they do not use their parameters.
// swiftformat:disable unusedArguments

/// A function that a caller can pass instead of `nil`.
func open() {}

/// The second function for an expression with two names.
func close() {}

/// A function whose closure has a parameter.
func forward(_ step: Int) -> Int {
    step + 1
}

/// The second function with a parameter.
func back(_ step: Int) -> Int {
    step - 1
}

/// A function whose closure needs a label and `&`.
func change(_ value: inout Int, by step: Int) {}

/// A function whose closure needs `try` and `await`.
func load(at place: Int, _ name: String) async throws -> Int {
    place
}

/// A function that no closure can call, because `$0` is an array.
func many(_ values: Int...) {}

/// Expects an optional function that is not `@Sendable`, as the actions of SwiftUI are.
func take(_ action: (() -> Void)?) {}

/// Expects a function that is not `@Sendable`.
func keep(_ action: @escaping () -> Void) {}

/// Expects two functions, so one call can have two errors.
func takeBoth(_ first: (() -> Void)?, _ second: (() -> Void)?) {}

/// Runs a closure that belongs to the actor of its caller.
func perform(_ action: () -> Void) {}

/// Runs a closure that belongs to no actor.
func send(_ action: @Sendable () -> Void) {}

/// Expects a function of the main actor.
func takeMain(_ action: (@MainActor () -> Void)?) {}

/// Expects the function that `change` is.
func takeChange(_ action: ((inout Int, Int) -> Void)?) {}

/// Expects the function that `load` is.
func takeLoad(_ action: ((Int, String) async throws -> Int)?) {}

/// Expects the function that `many` is.
func takeMany(_ action: ((Int...) -> Void)?) {}

/// Expects a function that makes a value.
func takeMake(_ make: ((Int) -> Item)?) {}

/// Expects a case with a value.
func takeCase(_ make: ((Double) -> Shape)?) {}

/// The type whose case is a function.
enum Shape {
    /// The case that the expressions name.
    case circle(radius: Double)
}

// The marks have to stand on the lines of their expressions.
// swiftformat:disable wrap
// swiftlint:disable line_length

/// The value type whose methods the expressions name.
struct Item {
    /// The state that a mutating method can change.
    var count = 0

    /// Makes a value that takes no part in the check.
    init() {}

    /// The initializer that an expression names.
    init(count: Int) {
        self.count = count
    }

    /// The instance method that the expressions name.
    func run() {}

    /// The static method that the expressions name.
    static func all() {}

    /// Names methods without a base.
    func names(_ isActive: Bool) {
        take(isActive ? run : nil) // error: write '{ run() }' instead of 'run' in this '? :' expression; the compiler cannot choose a type for the function's name
        take(isActive ? Self.all : nil) // error: write '{ Self.all() }' instead of 'Self.all' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Names a method where a closure cannot capture `self`.
    mutating func change(_ isActive: Bool) {
        count += 1
        take(isActive ? run : nil) // error: use 'if' and 'else' instead of this '? :' expression; the compiler cannot choose a type for it
    }
}

/// The class whose methods need `self` in a closure.
final class Store: Sendable {
    /// The value whose method an expression names.
    let item = Item()

    /// The instance method that the expressions name.
    func run() {}

    /// Names methods whose closure has to name `self`.
    func names(_ isActive: Bool) {
        take(isActive ? run : nil) // error: write '{ self.run() }' instead of 'run' in this '? :' expression; the compiler cannot choose a type for the function's name
        take(isActive ? item.run : nil) // error: write '{ self.item.run() }' instead of 'item.run' in this '? :' expression; the compiler cannot choose a type for the function's name
    }
}

/// Names one function. The compiler must name the closure that calls it.
func oneName(_ isActive: Bool, item: Item, store: Store, sent: @escaping @Sendable () -> Void) {
    take(isActive ? open : nil) // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    take(isActive ? nil : open) // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    take(isActive ? sent : nil) // error: write '{ sent() }' instead of 'sent' in this '? :' expression; the compiler cannot choose a type for the function's name
    take(isActive ? item.run : nil) // error: write '{ item.run() }' instead of 'item.run' in this '? :' expression; the compiler cannot choose a type for the function's name
    take(isActive ? store.item.run : nil) // error: write '{ store.item.run() }' instead of 'store.item.run' in this '? :' expression; the compiler cannot choose a type for the function's name
    take(isActive ? Item.all : nil) // error: write '{ Item.all() }' instead of 'Item.all' in this '? :' expression; the compiler cannot choose a type for the function's name
    takeMake(isActive ? Item.init(count:) : nil) // error: write '{ Item(count: $0) }' instead of 'Item.init(count:)' in this '? :' expression; the compiler cannot choose a type for the function's name
    takeCase(isActive ? Shape.circle : nil) // error: write '{ Shape.circle(radius: $0) }' instead of 'Shape.circle' in this '? :' expression; the compiler cannot choose a type for the function's name
    takeChange(isActive ? change : nil) // error: write '{ change(&$0, by: $1) }' instead of 'change' in this '? :' expression; the compiler cannot choose a type for the function's name
    takeLoad(isActive ? load : nil) // error: write '{ try await load(at: $0, $1) }' instead of 'load' in this '? :' expression; the compiler cannot choose a type for the function's name
    let action: (() -> Void)? = isActive ? open : nil // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
}

/// Names a method of the main actor where the context expects a function without an actor.
@MainActor func mainActor(_ isActive: Bool, screen: Screen) {
    take(isActive ? screen.save : nil) // error: write '{ screen.save() }' instead of 'screen.save' in this '? :' expression; the compiler cannot choose a type for the function's name
}

/// Names methods of the main actor inside closures. Only the first closure belongs to that actor.
@MainActor func insideClosures(_ isActive: Bool, screen: Screen) {
    perform {
        take(isActive ? screen.save : nil) // error: write '{ screen.save() }' instead of 'screen.save' in this '? :' expression; the compiler cannot choose a type for the function's name
    }
    send {
        take(isActive ? screen.save : nil) // error: use 'if' and 'else' instead of this '? :' expression; the compiler cannot choose a type for it
    }
}

/// Names a method of the main actor where a closure cannot call it.
func otherActor(_ isActive: Bool, screen: Screen) {
    take(isActive ? screen.save : nil) // error: use 'if' and 'else' instead of this '? :' expression; the compiler cannot choose a type for it
}

/// The type of the main actor, as a view is.
@MainActor struct Screen {
    /// The method that the expressions name.
    func save() {}
}

/// Names several functions. Each of them has to become a closure.
func severalNames(_ isActive: Bool, _ isLast: Bool) -> (Int) -> Int {
    keep(isActive ? open : {}) // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    keep(isActive ? open : close) // error: write a closure such as '{ open() }' instead of each function name in this '? :' expression; the compiler cannot choose a type for the names
    take(isActive ? open : isLast ? close : nil) // error: write a closure such as '{ open() }' instead of each function name in this '? :' expression; the compiler cannot choose a type for the names
    return isActive ? back : forward // error: write a closure such as '{ back($0) }' instead of each function name in this '? :' expression; the compiler cannot choose a type for the names
}

/// Writes functions where a closure does not help or where the compiler does not write the call.
func noClosure(_ isActive: Bool) {
    takeMain(isActive ? open : nil) // error: use 'if' and 'else' instead of this '? :' expression; the compiler cannot choose a type for it
    takeMain(isActive ? { open() } : nil) // error: use 'if' and 'else' instead of this '? :' expression; the compiler cannot choose a type for it
    takeMany(isActive ? many : nil) // error: use 'if' and 'else' instead of this '? :' expression; the compiler cannot choose a type for it
    take(isActive ? Item().run : nil) // error: use 'if' and 'else' instead of this '? :' expression; the compiler cannot choose a type for it
    take(isActive ? open as @Sendable () -> Void : nil) // error: use 'if' and 'else' instead of this '? :' expression; the compiler cannot choose a type for it
}

// swiftlint:enable line_length
// swiftformat:enable wrap

/// Writes the closures that the errors name. The compiler must accept all of them.
func closures(_ isActive: Bool, _ isLast: Bool, item: Item, store: Store) -> (Int) -> Int {
    take(isActive ? { open() } : nil)
    take(isActive ? { item.run() } : nil)
    take(isActive ? { store.item.run() } : nil)
    take(isActive ? { Item.all() } : nil)
    take(isActive ? { open() } : isLast ? { close() } : nil)
    takeBoth(isActive ? { open() } : nil, isLast ? { close() } : nil)
    takeMake(isActive ? { Item(count: $0) } : nil)
    takeCase(isActive ? { Shape.circle(radius: $0) } : nil)
    takeChange(isActive ? { change(&$0, by: $1) } : nil)
    takeLoad(isActive ? { try await load(at: $0, $1) } : nil)
    keep(isActive ? { open() } : { close() })
    return isActive ? { back($0) } : { forward($0) }
}

/// Writes expressions with the names of functions that always had a type.
func accepted(_ isActive: Bool, closure: @escaping () -> Void) {
    take(open)
    take(isActive ? open : close)
    take(isActive ? closure : nil)
    keep(isActive ? open : closure)
    let action = isActive ? open : nil
    take(action)
    if isActive {
        takeMain { open() }
    } else {
        takeMain(nil)
    }
}
