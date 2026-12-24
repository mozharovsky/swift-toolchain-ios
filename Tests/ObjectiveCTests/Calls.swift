import Foundation
import Observation

/// A class with members that code can use through `AnyObject`.
class Counter: NSObject {
    /// A property that code reads through `AnyObject`.
    @objc var tally = 1

    /// A method that code calls and copies through `AnyObject`.
    @objc func addTally(_ number: Int) -> Int {
        tally + number
    }
}

/// A protocol with requirements that a class can leave out.
@objc protocol Listener {
    /// The compiler has no code for a call of this requirement.
    @objc optional func prepare() async
    /// The compiler can call this one.
    @objc optional func finish(then: @escaping () -> Void)
}

/// Collects the results of its statements.
@resultBuilder
enum Numbers {
    /// Returns the results in their order.
    static func buildBlock(_ numbers: Int?...) -> [Int?] {
        numbers
    }
}

/// Reads the member in initial values and in code that the compiler moves.
struct Values {
    /// A static property.
    static let stored: Int? = (Counter() as AnyObject).tally // error

    /// A property with an initial value that the compiler moves into its getter.
    lazy var later: Int? = (Counter() as AnyObject).tally // error

    /// A property whose statements the result builder rewrites.
    @Numbers var built: [Int?] {
        (Counter() as AnyObject).tally // error
    }

    /// A default argument is code of the caller.
    func read(_ number: Int? = (Counter() as AnyObject).tally) -> Int? { // error
        number
    }
}

/// Reads the member in a property that a macro copies. The copy adds no second error.
@Observable
final class Model {
    /// The macro moves the initial value.
    var number: Int? = (Counter() as AnyObject).tally // error
}

/// Runs a condition later.
func check(_ condition: @autoclosure () -> Bool) {
    _ = condition()
}

/// Uses members through values of the type `AnyObject`.
func useMembers(of object: AnyObject) {
    _ = object.tally // error
    _ = object.addTally?(1) // error
    _ = object.addTally.map { $0(1) } // error
    check(object.tally == 1) // error
    _ = object.isEqual(nil) // error
    let read = { object.tally } // error
    _ = read()
}

/// Uses a requirement that the compiler cannot call and one that it can.
func notify(_ listener: any Listener) async {
    await listener.prepare?() // error
    listener.finish?(then: {})
}

/// Uses members whose types the compiler knows.
func useCounter(_ object: AnyObject) {
    guard let counter = object as? Counter else {
        return
    }
    _ = counter.tally
    _ = counter.perform(#selector(Counter.addTally(_:)), with: nil)
}
