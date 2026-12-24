/// Copies a stored property into a peer, as `@Observable` does for the properties of a class.
@attached(peer, names: prefixed(_))
macro ObservationTracked() =
    #externalMacro(module: "ObservationMacros", type: "ObservationTrackedMacro")

/// Marks the copies that `ObservationTracked` makes.
@attached(accessor, names: named(willSet))
macro ObservationIgnored() =
    #externalMacro(module: "ObservationMacros", type: "ObservationIgnoredMacro")

/// Causes a warning at each use.
@available(*, deprecated)
func old() -> Int {
    1
}

/// A class with initial values that the compiler checks in the file and again in each expansion.
final class Model {
    /// The copy has no source location of its own.
    @ObservationTracked
    var count = old()

    /// The copy names the closing brace of `old()` as its source location.
    @ObservationTracked
    var closure = {
        #sourceLocation(file: "Expansions.swift", line: 15)
        old()
        #sourceLocation()
    }

    /// The macro names the location of the copied observer by the path of this file.
    @ObservationTracked
    var observed = 1 {
        didSet {
            _ = old()
        }
    }
}
