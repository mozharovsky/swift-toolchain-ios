/// A counter for the arm64 object check.
///
/// The check looks for the initializer and the method among the object's symbols.
public struct Counter {
    /// The current count. The check compares the code of its accessors with the code of the
    /// bootstrap release.
    public var value: Int

    /// Creates a counter that starts at the given count. The check looks for this initializer's
    /// symbol.
    public init(value: Int) {
        self.value = value
    }

    /// Adds a step to the count and traps when the sum overflows. The check looks for this method's
    /// symbol.
    public mutating func increment(by step: Int) {
        value += step
    }
}

/// Returns the sum of the values, so the object also references the standard library.
public func total(_ values: [Int]) -> Int {
    values.reduce(0, +)
}
