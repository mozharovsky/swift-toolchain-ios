import Foundation

/// Overrides a method that a class in the other file declares.
class Derived: Base {
    /// The override shares the selector of `Base.title()`.
    override func title() -> String {
        "derived"
    }
}

/// A class whose method has the name of another one and a different type.
class Other: NSObject {
    /// Returns another type than `Base.title()`.
    @objc func title() -> Int {
        1
    }
}

/// A class that adopts the delegate protocol and inherits the methods from another file.
class DocumentDelegate: DocumentCounter, XMLParserDelegate {}
