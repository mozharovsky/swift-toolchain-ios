/// The size of one framework's executable on a device beside its limit.
package struct LibrarySize: Equatable, Sendable {
    /// The name of the framework in the manifest and in the limits.
    package let name: String
    /// The size of the executable in bytes, without the resources of the framework.
    package let bytes: UInt64
    /// The largest allowed size in bytes. An executable of exactly this size passes.
    package let limit: UInt64

    /// Whether the executable is larger than its limit, so that a release must not contain it.
    package var exceedsLimit: Bool {
        bytes > limit
    }
}
