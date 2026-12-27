// Each row shows the names of the parameters, which no body needs.
// swiftformat:disable unusedArguments

/// The type whose members `CompletionRows.cmake` lists. `Rows.txt` holds the expected rows.
struct Shelf {
    /// A row whose parameter has no label.
    func paint(_ color: Int) {}

    /// A row whose parameters have a label with another name and a label with the same name.
    func move(to place: Int, width: Int) {}

    /// A row whose last argument is a closure.
    func filter(_ isIncluded: (Int) -> Bool) {}

    /// A row whose parameter has no name. The colon in its description is an annotation, and the
    /// name must not get it.
    func mark(_: Int) {}

    /// A row that is unsafe because of a parameter.
    func read(_ pointer: UnsafePointer<Int>) {}

    /// Two rows. Both are unsafe, because a use of a member counts every parameter.
    func open(_ index: Int, error: UnsafePointer<Int>? = nil) {}

    /// Two rows without an argument for the address. Both are unsafe because of its type.
    func log(_ index: Int, at address: UnsafeRawPointer = #dsohandle, width: Int = 1) {}

    /// A row that is unsafe because of the closure's parameter.
    func visit(_ body: (UnsafePointer<Int>) -> Void) {}

    /// A row that is unsafe because of the result.
    func base() -> UnsafeRawPointer? { nil }

    /// A row that the attribute makes safe.
    @safe func check(_ pointer: UnsafePointer<Int>) {}

    /// A row that the attribute makes unsafe.
    @unsafe func force() {}
}

/// Holds the cursor after `shelf.`.
func list(_ shelf: Shelf) {
    shelf.
}

/// Holds the cursor after `unsafeBit`. The row comes from the module cache.
func cast() {
    unsafeBit
}

/// Two rows for a call and one for a reference. The call that leaves out `source` is safe.
func restock(_ count: Int, from source: UnsafeRawPointer? = nil) {}

/// Holds the cursor after `resto` where a call can stand.
func callRestock() {
    resto
}

/// Holds the cursor after `resto` where the context asks for the function itself.
let restocker: (Int, UnsafeRawPointer?) -> Void = resto

/// Holds the cursor after the at sign of a parameter's type.
func run(_ action: @MainActor () -> Void) {}

/// Holds the cursor after the at sign of an inherited type.
struct Crate: @unchecked Sendable {
    /// Holds the cursor at the start of a computed property, where an expression can stand.
    var total: Int {
        Int.zero
    }
}
