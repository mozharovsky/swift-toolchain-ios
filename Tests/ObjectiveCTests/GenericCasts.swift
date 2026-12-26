import Foundation

/// The value type of the caches that the program casts.
final class Note: NSObject {}

/// The value type in the target of each cast.
final class Count: NSObject {}

/// The type of the caches that the program creates.
typealias Notes = NSCache<NSString, Note>

/// Another type of the same generic class.
typealias Counts = NSCache<NSString, Count>

/// Casts a value in a function that the optimizer specializes.
func cast<Value, Target>(_ value: Value, to _: Target.Type) -> Target? {
    value as? Target
}

/// Casts with a source type that the compiler knows.
///
/// Each method casts to a type with other arguments. The method returns whether the cast succeeds.
/// The runtime ignores the arguments, so each cast does.
enum Casts {
    /// Casts with `as!`.
    @inline(never) static func force(_ notes: Notes) -> Bool {
        // swiftlint:disable:next force_cast
        ObjectIdentifier(notes as! Counts) == ObjectIdentifier(notes)
    }

    /// Casts with `as?`.
    @inline(never) static func attempt(_ notes: Notes) -> Bool {
        (notes as? Counts) != nil
    }

    /// Casts with `is`.
    @inline(never) static func test(_ notes: Notes) -> Bool {
        notes is Counts
    }

    /// Casts in a `switch`.
    @inline(never) static func select(_ notes: Notes) -> Bool {
        switch notes {
        case is Counts: true
        default: false
        }
    }

    /// Casts an object whose class the optimizer finds.
    @inline(never) static func object(_ notes: Notes) -> Bool {
        let object: AnyObject = notes
        return (object as? Counts) != nil
    }

    /// Casts an optional.
    @inline(never) static func optional(_ notes: Notes?) -> Bool {
        (notes as? Counts) != nil
    }

    /// Casts in a generic function.
    @inline(never) static func generic(_ notes: Notes) -> Bool {
        cast(notes, to: Counts.self) != nil
    }

    /// Casts the elements of an array in a loop.
    @inline(never) static func loop(_ notes: [Notes]) -> Bool {
        for case is Counts in notes {
            return true
        }
        return false
    }

    /// Casts an array with `as?`.
    @inline(never) static func array(_ notes: [Notes]) -> Bool {
        (notes as? [Counts])?.count == notes.count
    }

    /// Casts an array with `as!`.
    @inline(never) static func forceArray(_ notes: [Notes]) -> Bool {
        // swiftlint:disable:next force_cast
        (notes as! [Counts]).count == notes.count
    }

    /// Casts to a generic superclass with other arguments.
    @inline(never) static func superclass(_ shelf: LabeledShelf<Note>) -> Bool {
        (shelf as? Shelf<Count>) != nil
    }

    /// Casts a map table.
    @inline(never) static func mapTable(_ table: NSMapTable<NSString, Note>) -> Bool {
        (table as? NSMapTable<NSString, Count>) != nil
    }

    /// Casts a hash table.
    @inline(never) static func hashTable(_ table: NSHashTable<Note>) -> Bool {
        (table as? NSHashTable<Count>) != nil
    }

    /// Casts an object to its own type.
    @inline(never) static func sameObject(_ notes: Notes) -> Bool {
        let object: AnyObject = notes
        return (object as? Notes) != nil
    }

    /// Casts a value to its own type in a generic function.
    @inline(never) static func sameGeneric(_ notes: Notes) -> Bool {
        cast(notes, to: Notes.self) != nil
    }

    /// Casts to the exact superclass type in a generic function.
    @inline(never) static func exactSuperclass(_ shelf: LabeledShelf<Note>) -> Bool {
        cast(shelf, to: Shelf<Note>.self) != nil
    }
}

/// Runs each cast and prints the names of those that do not call the runtime.
@main
enum GenericCasts {
    /// Fails if a cast does not succeed.
    static func main() {
        let notes = Notes()
        let casts: [(name: String, run: () -> Bool)] = [
            ("force", { Casts.force(notes) }),
            ("attempt", { Casts.attempt(notes) }),
            ("test", { Casts.test(notes) }),
            ("select", { Casts.select(notes) }),
            ("object", { Casts.object(notes) }),
            ("optional", { Casts.optional(notes) }),
            ("generic", { Casts.generic(notes) }),
            ("loop", { Casts.loop([notes]) }),
            ("array", { Casts.array([notes]) }),
            ("forceArray", { Casts.forceArray([notes]) }),
            ("superclass", { Casts.superclass(LabeledShelf()) }),
            ("mapTable", { Casts.mapTable(NSMapTable()) }),
            ("hashTable", { Casts.hashTable(NSHashTable()) }),
            ("sameObject", { Casts.sameObject(notes) }),
            ("sameGeneric", { Casts.sameGeneric(notes) }),
            ("exactSuperclass", { Casts.exactSuperclass(LabeledShelf()) }),
        ]
        var removed: [String] = []
        for cast in casts {
            let count = runtimeCastCount()
            precondition(cast.run(), "The cast \(cast.name) failed.")
            if runtimeCastCount() == count { removed.append(cast.name) }
        }
        print(removed.joined(separator: " "))
    }
}
