/// A class whose members refer to the first type of each pair.
class First {
    /// A member whose type is a protocol in both classes.
    @objc weak var delegate: Reader?

    /// A member without a check of the lifetime.
    @objc unowned(unsafe) var parent: Reader?

    /// A member that is never nil.
    @objc unowned var owner: Item

    /// A member whose type is a class here and a protocol in the other class.
    @objc weak var target: Item?

    /// A member whose type in the other class is a subclass.
    @objc weak var item: Item?

    /// A member of the class itself.
    @objc nonisolated(unsafe) weak static var shared: Reader?

    /// Creates an object with an owner.
    init(owner: Item) {
        self.owner = owner
    }
}

/// A class whose members have the same names and the second type of each pair.
class Second {
    /// A member whose type is a protocol in both classes.
    @objc weak var delegate: Writer?

    /// A member without a check of the lifetime.
    @objc unowned(unsafe) var parent: Writer?

    /// A member that is never nil.
    @objc unowned var owner: Shelf

    /// A member whose type is a protocol here and a class in the other class.
    @objc weak var target: Writer?

    /// A member whose type in the other class is a superclass.
    @objc weak var item: Book?

    /// A member of the class itself.
    @objc nonisolated(unsafe) weak static var shared: Writer?

    /// Creates an object with an owner.
    init(owner: Shelf) {
        self.owner = owner
    }
}

/// Reads members of an object whose class the compiler does not know.
func read(_ value: AnyObject, _ optional: AnyObject?, _ type: AnyClass) {
    _ = value.delegate // error: ambiguous use of 'delegate'
    _ = value.source // error: ambiguous use of 'source'
    _ = value.parent // error: ambiguous use of 'parent'
    _ = value.owner // error: ambiguous use of 'owner'
    _ = value.target // error: ambiguous use of 'target'
    _ = type.shared // error: ambiguous use of 'shared'
    _ = optional?.delegate // error: ambiguous use of 'delegate'
}

/// Reads members with a type that only one of the classes fits.
func readKnownTypes(_ value: AnyObject) -> Reader? {
    let book: Book?? = value.item
    _ = book
    _ = value.item
    return value.delegate as Reader?? ?? nil
}

/// A class that other classes can inherit from.
class Player {
    /// The delegate of the player.
    weak var observer: Item?
}

/// A class that declares the inherited member again with another type.
class VideoPlayer: Player {
    // swiftlint:disable line_length
    /// The delegate of the video player.
    weak var observer: Shelf? // error: property 'observer' with type 'Shelf?' cannot override a property with type 'Item?'
    // swiftlint:enable line_length

    /// Reads the member, which needs no Objective-C.
    func stop() {
        _ = observer // error: ambiguous use of 'observer'
    }
}
