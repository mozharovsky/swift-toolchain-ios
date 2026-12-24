import Foundation

/// A class without a method for a requirement of the other file.
class Adopter: NSObject, Sized {} // error

/// A class without methods for a protocol that no imported class adopts.
class Waiting: NSObject, Finishing {}

/// The extension implements a requirement that a class in the other file connects with the SDK.
extension NSNull: Startable {
    /// A hidden subclass can have a method with the selector and other types.
    func start() {} // error
}

/// The extension implements a requirement, and only the other file declares the conformance.
extension NSNull {
    /// A hidden subclass can have a method with the selector and other types.
    @objc func cancel() {} // error
}
