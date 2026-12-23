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

/// The compiler checks each initial value in the file and again in the expansion of the macro.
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
}
