/// A counter for the arm64 object check.
///
/// The check looks for the initializer and the method among the object's symbols.
public struct Counter {
    /// The current count.
    public var value: Int

    /// Creates a counter that starts at the given count.
    public init(value: Int) {
        self.value = value
    }

    /// Adds a step to the count and traps when the sum overflows.
    public mutating func increment(by step: Int) {
        value += step
    }
}

/// Returns the sum of the values, so the object also references the standard library.
public func total(_ values: [Int]) -> Int {
    values.reduce(0, +)
}
