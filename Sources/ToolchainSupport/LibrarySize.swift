/// The size of one framework's executable on a device beside its limit.
package struct LibrarySize: Equatable, Sendable {
    /// The name of the framework.
    package let name: String
    /// The size of the executable in bytes, without the resources of the framework.
    package let bytes: UInt64
    /// The largest allowed size in bytes.
    package let limit: UInt64

    /// Whether the executable is larger than its limit. An equal size is allowed.
    package var exceedsLimit: Bool {
        bytes > limit
    }
}
