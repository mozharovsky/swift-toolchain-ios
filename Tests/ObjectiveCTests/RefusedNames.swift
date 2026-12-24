import CoreData
import Foundation

/// Names that the new selectors reserve.
class Reserved: NSObject {
    /// A method with a reserved name in the attribute.
    @objc(app_named) func named() {} // error
    /// A property with a reserved name in the attribute.
    @objc(app_key) var key = 1 // error
    /// A method whose Swift name gives it a reserved name.
    @objc func app_inferred() {} // error
}

/// A protocol whose requirement `NSArray` implements with its own method.
@objc protocol Counted {
    /// The requirement keeps its selector because of `NSArray`.
    @objc optional var count: Int { get }
}

/// `NSArray` implements the requirement.
extension NSArray: Counted {}

/// `NSDate` does not implement the requirement.
extension NSDate: Counted {} // error

/// A class that does not implement the requirement.
class Uncounted: NSObject, Counted {} // error

/// A managed property gets its accessors from Core Data. A managed method has no body.
class Record: NSManagedObject {
    /// Core Data finds the accessors by the property's name.
    @NSManaged var title: String?
    /// Nothing can check the types of this method.
    @NSManaged func addItems(_ items: NSSet) // error
}

/// The extension implements the requirement for a class that can have hidden subclasses.
extension NSNull: Counted {
    /// A hidden subclass can have a method with the selector and other types.
    var count: Int { 0 } // error
}

/// The accessors of a managed property keep their selectors.
extension NSManagedObject {
    /// A hidden subclass can have a property with the name and another type.
    @NSManaged var note: String? // error
}
