/// Stands for the function that a failed check of the standard library calls.
@_silgen_name("fail") func fail()

/// A check that the compiler inlines into its callers.
@inline(__always) func check(_ condition: Bool) {
    if !condition {
        fail()
    }
}

/// Calls the check from code that belongs to another file, such as the code that a macro moves.
///
/// The inlined code consists only of the call that ends the program, so the debug information
/// knows the place of the check only from the record of the inlined call.
public func caller(_ count: Int) {
    #sourceLocation(file: "Moved.swift", line: 100)
    check(count > 0)
    #sourceLocation()
}

/// A requirement whose thunk contains an inlined call.
public protocol Worker {
    /// Makes the compiler write the thunk that `InlinedCallFiles.cmake` checks.
    func work()
}

/// The compiler writes a thunk that calls `work()` for the protocol, and it inlines the method
/// there. The thunk is not in the source, so the debug information must not give the call a file.
public struct Baker: Worker {
    /// Calls a function that the compiler does not inline.
    public func work() {
        fail()
    }
}
