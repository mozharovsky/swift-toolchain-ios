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

/// A managed property gets its accessors from Core Data. A managed method has no body.
class Record: NSManagedObject {
    /// Core Data finds the accessors by the property's name.
    @NSManaged var title: String?
    /// Nothing can check the types of this method.
    @NSManaged func addItems(_ items: NSSet) // error
}
