// `StackObjects.cmake` reads the comments that start with "stack in" and "heap in". Each one names
// a function and the class of an object that the function creates.

import ObjectiveC
import StackObjectsModule

/// The number of objects that ended. Each deinit changes it, so the optimizer cannot remove one.
nonisolated(unsafe) var ended = 0

/// An object with a value that a function can read.
protocol Numbered: AnyObject {
    /// The value of the object.
    var number: Int { get }
}

/// Reads an object without letting it escape. The call keeps the object in the code.
@inline(never)
func read<Object: Numbered>(_ object: Object) -> Int { object.number }

/// Reads an array without letting its storage escape.
@inline(never)
func read(_ numbers: [Int]) -> Int { numbers[0] &+ numbers[1] }

/// A class without a deinit.
final class Plain: Numbered {
    /// The value of the object.
    var number = 1
}

/// A class with a written deinit.
final class Counted: Numbered {
    /// The value of the object.
    var number = 1

    /// Changes a global variable, so the optimizer cannot remove the object.
    deinit {
        ended += number
    }
}

/// A class whose written deinit does nothing.
final class Empty: Numbered {
    /// The value of the object.
    var number = 1

    /// Counts as written, although it does nothing.
    deinit {}
}

/// A superclass with a written deinit in the same module.
class Base: Numbered {
    /// The value of the object.
    final var number = 1

    /// Keeps the objects of ``Derived`` on the heap.
    deinit {
        ended += 1
    }
}

/// A class that only inherits a written deinit.
final class Derived: Base {}

/// A generic class without a deinit.
final class PlainBox<Value>: Numbered {
    /// The value of the object.
    var number = 1

    /// A value of the generic type.
    var value: Value?
}

/// A generic class with a written deinit.
final class CountedBox<Value>: Numbered {
    /// The value of the object.
    var number = 1

    /// A value of the generic type.
    var value: Value?

    /// Counts the end of an object of a generic class.
    deinit {
        ended += 1
    }
}

/// A class whose superclass is in another module and has no deinit.
final class PlainChild: PlainBase, Numbered {}

/// A class whose superclass is in another module and has a written deinit.
final class CountedChild: CountedBase, Numbered {}

/// A class without a deinit whose property holds an object with one.
final class Parent: Numbered {
    /// The object in the property.
    let child = Counted()

    /// The value of the object in the property.
    var number: Int { child.number }
}

/// An actor with a written deinit.
actor Account: Numbered {
    /// The value of the object.
    nonisolated let number = 1

    /// Counts the end of an actor.
    deinit {
        ended += 1
    }
}

/// A class below a class of Objective-C. Its objects are on the heap with every compiler.
final class Below: NSObject, Numbered {
    /// The value of the object.
    var number = 1

    /// Counts the end of an object whose memory Objective-C allocates.
    deinit {
        ended += 1
    }
}

// stack in plain: Plain
/// Creates an object whose class has no deinit.
@_silgen_name("plain")
public func plain() -> Int { read(Plain()) }

// heap in counted: Counted
/// Creates an object whose class has a written deinit.
@_silgen_name("counted")
public func counted() -> Int { read(Counted()) }

// heap in empty: Empty
/// Creates an object whose class has an empty deinit.
@_silgen_name("empty")
public func empty() -> Int { read(Empty()) }

// heap in derived: Derived
/// Creates an object whose superclass has a written deinit.
@_silgen_name("derived")
public func derived() -> Int { read(Derived()) }

// stack in plainBox: PlainBox<Int>
/// Creates an object of a generic class without a deinit.
@_silgen_name("plainBox")
public func plainBox() -> Int { read(PlainBox<Int>()) }

// heap in countedBox: CountedBox<Int>
/// Creates an object of a generic class with a written deinit.
@_silgen_name("countedBox")
public func countedBox() -> Int { read(CountedBox<Int>()) }

// stack in plainChild: PlainChild
/// Creates an object whose superclass is in another module.
@_silgen_name("plainChild")
public func plainChild() -> Int { read(PlainChild()) }

// heap in countedChild: CountedChild
/// Creates an object whose superclass in another module has a written deinit.
@_silgen_name("countedChild")
public func countedChild() -> Int { read(CountedChild()) }

// stack in parent: Parent
// heap in parent: Counted
/// Creates an object in a property of another one. Each counts by its own class.
@_silgen_name("parent")
public func parent() -> Int { read(Parent()) }

// heap in account: Account
/// Creates an actor with a written deinit.
@_silgen_name("account")
public func account() -> Int { read(Account()) }

// heap in below: Below
/// Creates an object whose superclass is a class of Objective-C.
@_silgen_name("below")
public func below() -> Int { read(Below()) }

// stack in arrays: _ContiguousArrayStorage<Int>
/// Creates arrays in a loop. Their storage has a written deinit in the standard library.
@_silgen_name("arrays")
public func arrays(_ count: Int) -> Int {
    var result = 0
    for number in 0 ..< count {
        result &+= read([number, number &+ 1])
    }
    return result
}
