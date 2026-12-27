/// The first of two classes whose members have the same names and different types. A use through
/// `AnyObject` finds the members of both classes, and the compiler has to compare them.
class First {
    /// The weak member of the check. Neither protocol inherits from the other, and a use of the
    /// member without a type is ambiguous.
    @objc weak var delegate: Reader?

    /// The member with the storage that an `assign` property of Objective-C has in Swift.
    @objc unowned(unsafe) var parent: Reader?

    /// The `unowned` member of the check, whose type is no optional.
    @objc unowned var owner: Item

    /// The member that compares a class with a protocol.
    @objc weak var target: Item?

    /// The member that compares a class with its subclass. The compiler prefers the subclass, and a
    /// use without a type has no error.
    @objc weak var item: Item?

    /// The static member of the check. A use through `AnyClass` finds it in both classes.
    @objc nonisolated(unsafe) weak static var shared: Reader?

    /// Gives the `unowned` member the value that Swift requires. No test creates the object.
    init(owner: Item) {
        self.owner = owner
    }
}

/// The second of the two classes. Each member has the storage of the member in `First`.
class Second {
    /// The member that `read` finds beside `First.delegate`.
    @objc weak var delegate: Writer?

    /// The member that `read` finds beside `First.parent`.
    @objc unowned(unsafe) var parent: Writer?

    /// The member that `read` finds beside `First.owner`.
    @objc unowned var owner: Shelf

    /// The member that `read` finds beside `First.target`.
    @objc weak var target: Writer?

    /// The member that `readKnownTypes` expects instead of `First.item`.
    @objc weak var item: Book?

    /// The member that `read` finds beside `First.shared`.
    @objc nonisolated(unsafe) weak static var shared: Writer?

    /// Gives the `unowned` member the value that Swift requires. No test creates the object.
    init(owner: Shelf) {
        self.owner = owner
    }
}

/// Uses each pair of members without a type. The check requires an ordinary error in every line.
func read(_ value: AnyObject, _ optional: AnyObject?, _ type: AnyClass) {
    _ = value.delegate // error: ambiguous use of 'delegate'
    _ = value.source // error: ambiguous use of 'source'
    _ = value.parent // error: ambiguous use of 'parent'
    _ = value.owner // error: ambiguous use of 'owner'
    _ = value.target // error: ambiguous use of 'target'
    _ = type.shared // error: ambiguous use of 'shared'
    _ = optional?.delegate // error: ambiguous use of 'delegate'
}

/// Uses members where one of the pair is the better choice. The check allows no error here.
func readKnownTypes(_ value: AnyObject) -> Reader? {
    let book: Book?? = value.item
    _ = book
    _ = value.item
    return value.delegate as Reader?? ?? nil
}

/// The superclass of the case without Objective-C.
class Player {
    /// The member that `VideoPlayer` declares again with a type that does not fit.
    weak var observer: Item?
}

/// The subclass whose own member and inherited member have the same name. Swift classes alone
/// brought the compiler to the same comparison.
class VideoPlayer: Player {
    // swiftlint:disable line_length
    /// The declaration with the error that a person has to correct.
    weak var observer: Shelf? // error: property 'observer' with type 'Shelf?' cannot override a property with type 'Item?'
    // swiftlint:enable line_length

    /// Uses the name that the class and its superclass both declare.
    func stop() {
        _ = observer // error: ambiguous use of 'observer'
    }
}
