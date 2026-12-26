import Foundation

/// The value type of the caches that the program casts. A wrong cast reads it as a ``Count``.
final class Note: NSObject {}

/// The value type in the target of a cast. It is no subclass of ``Note``.
final class Count: NSObject {}

/// The type of the caches that the program creates.
typealias Notes = NSCache<NSString, Note>

/// Another type of the same generic class.
typealias Counts = NSCache<NSString, Count>

/// Casts a value between two types that the caller selects.
///
/// With `-Onone`, the function passes the types to the runtime. The optimizer makes a copy of the
/// function for the types of each caller, so it knows them there.
func cast<Value, Target>(_ value: Value, to _: Target.Type) -> Target? {
    value as? Target
}

/// The casts that ``GenericCasts/main()`` runs.
///
/// Each method returns whether its cast succeeds. The runtime ignores type arguments, so each cast
/// does. The first methods cast to a type with other arguments and must call the runtime. The last
/// three casts cannot give an object a wrong type, and the optimizer removes them.
enum Casts {
    /// Casts with `as!`. The unpatched compiler returns the object without a call at every level.
    @inline(never) static func force(_ notes: Notes) -> Bool {
        // swiftlint:disable:next force_cast
        ObjectIdentifier(notes as! Counts) == ObjectIdentifier(notes)
    }

    /// Casts with `as?`. The unpatched compiler wraps the object without a call.
    @inline(never) static func attempt(_ notes: Notes) -> Bool {
        (notes as? Counts) != nil
    }

    /// Casts with `is`. The unpatched compiler replaces the test with `true`.
    @inline(never) static func test(_ notes: Notes) -> Bool {
        notes is Counts
    }

    /// Casts in a `switch`. The unpatched compiler always takes the first case.
    @inline(never) static func select(_ notes: Notes) -> Bool {
        switch notes {
        case is Counts: true
        default: false
        }
    }

    /// Casts an object without a static class. Only the optimizer finds the class of the source.
    @inline(never) static func object(_ notes: Notes) -> Bool {
        let object: AnyObject = notes
        return (object as? Counts) != nil
    }

    /// Casts an optional. The program tests for nil itself and leaves the object to the runtime.
    @inline(never) static func optional(_ notes: Notes?) -> Bool {
        (notes as? Counts) != nil
    }

    /// Casts with `cast(_:to:)`. The unpatched compiler removes only the optimized cast.
    @inline(never) static func generic(_ notes: Notes) -> Bool {
        cast(notes, to: Counts.self) != nil
    }

    /// Casts in the pattern of a loop. The pattern casts each element on its own.
    @inline(never) static func loop(_ notes: [Notes]) -> Bool {
        for case is Counts in notes {
            return true
        }
        return false
    }

    /// Casts an array with `as?`.
    ///
    /// With `-Onone`, the standard library calls the runtime, and the program does not count it.
    /// With optimization, the code of the library becomes a part of the program.
    @inline(never) static func array(_ notes: [Notes]) -> Bool {
        (notes as? [Counts])?.count == notes.count
    }

    /// Casts an array with `as!`.
    ///
    /// The standard library first compares the classes of the elements. The class is the same for
    /// both types, so the optimized program makes only this call.
    @inline(never) static func forceArray(_ notes: [Notes]) -> Bool {
        // swiftlint:disable:next force_cast
        (notes as! [Counts]).count == notes.count
    }

    /// Casts to a generic superclass with other arguments.
    ///
    /// Swift warns that the cast always fails. The runtime does not know the arguments, so the cast
    /// succeeds.
    @inline(never) static func superclass(_ shelf: LabeledShelf<Note>) -> Bool {
        (shelf as? Shelf<Count>) != nil
    }

    /// Casts a map table. The rule is not limited to `NSCache`.
    @inline(never) static func mapTable(_ table: NSMapTable<NSString, Note>) -> Bool {
        (table as? NSMapTable<NSString, Count>) != nil
    }

    /// Casts a hash table. The class has one type argument instead of two.
    @inline(never) static func hashTable(_ table: NSHashTable<Note>) -> Bool {
        (table as? NSHashTable<Count>) != nil
    }

    /// Casts an object to its own type. The optimizer removes the cast when it finds the class.
    @inline(never) static func sameObject(_ notes: Notes) -> Bool {
        let object: AnyObject = notes
        return (object as? Notes) != nil
    }

    /// Casts a value to its own type with `cast(_:to:)`. Only `-Onone` leaves a call.
    @inline(never) static func sameGeneric(_ notes: Notes) -> Bool {
        cast(notes, to: Notes.self) != nil
    }

    /// Casts to the exact superclass type. The type argument is the same, so the cast is safe.
    @inline(never) static func exactSuperclass(_ shelf: LabeledShelf<Note>) -> Bool {
        cast(shelf, to: Shelf<Note>.self) != nil
    }
}

/// The program that `ObjectiveCGenericCasts.cmake` runs.
@main
enum GenericCasts {
    /// Prints the names of the casts that do not call the runtime.
    ///
    /// The check knows which casts have no call at each level of optimization and compares the
    /// names. The program ends with an error if a cast does not succeed.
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
