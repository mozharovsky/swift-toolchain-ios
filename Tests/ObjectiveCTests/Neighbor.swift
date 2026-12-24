import Foundation

/// A protocol whose requirement `NSArray` implements with its own method.
@objc protocol Sized {
    /// The requirement keeps its selector because of `NSArray`.
    @objc optional var count: Int { get }
}

/// `NSArray` implements the requirement.
extension NSArray: Sized {}

/// A protocol whose requirement `Operation` implements with its own method.
@objc protocol Startable {
    /// The requirement keeps its selector because of `Operation`.
    func start()
}

/// `Operation` implements the requirement.
extension Operation: Startable {}

/// Another protocol whose requirement `Operation` implements.
@objc protocol Cancelable {
    /// The requirement keeps its selector because of `Operation`.
    func cancel()
}

/// `Operation` implements the requirement.
extension Operation: Cancelable {}

/// An extension in the other file implements the requirement.
extension NSNull: Cancelable {}

/// A protocol that only classes of the program adopt.
@objc protocol Finishing {
    /// No class implements this requirement.
    @objc optional func finish()
}

/// Returns an object of a class that only this function sees.
func makeLocal(_ value: some Any) -> NSObject {
    /// A class with Objective-C members.
    class Local: NSObject {
        /// A property.
        @objc var key = 1
        /// A method.
        @objc func tap(_: Int) {}
    }
    let make = { () -> NSObject in
        /// A class with Objective-C members in a closure.
        class InClosure: NSObject {
            /// A property with an initial value.
            @objc lazy var late = 5
        }
        _ = value
        return InClosure()
    }
    return Bool.random() ? Local() : make()
}

/// A class with errors, as in a file that someone is still writing.
class Unfinished: NSObject, Finishing {
    /// The type does not exist.
    @objc var item: Missing?
    /// The parameter has no Objective-C type.
    @objc func use(_: (Int, Int)) {}
}
