package import Foundation

/// The largest allowed size of each framework's executable on a device.
///
/// An application contains every framework, so each of them counts toward its download. A larger
/// framework needs a change of the limit, and a review sees that change.
package struct LibrarySizeLimits: Equatable, Sendable {
    /// The limits in bytes by framework name. ``check(_:)`` requires exactly the names of the
    /// manifest.
    package let bytes: [String: UInt64]

    /// Reads a JSON object with the name and the limit of every framework.
    ///
    /// - Parameter url: The file with the limits.
    /// - Returns: The limits, which ``check(_:)`` compares with a release.
    /// - Throws: ``ToolchainError`` if the file cannot be read or contains another structure.
    package static func load(from url: URL) throws(ToolchainError) -> Self {
        do {
            return try Self(
                bytes: JSONDecoder().decode([String: UInt64].self, from: Data(contentsOf: url)),
            )
        } catch {
            throw .unreadableFile("Read valid size limits at \(url.path). \(error)")
        }
    }

    /// Compares the frameworks of a release with their limits.
    ///
    /// - Parameter manifest: The manifest of the release.
    /// - Returns: One size for each framework, with the largest framework first.
    /// - Throws: ``ToolchainError`` if a framework records no device size, or if the frameworks
    ///   and the limits have different names.
    package func check(_ manifest: ArtifactManifest) throws(ToolchainError) -> [LibrarySize] {
        let names = Set(manifest.artifacts.map(\.name))
        let unused = bytes.keys.filter { !names.contains($0) }.sorted()
        guard unused.isEmpty else {
            throw .invalidArtifact(
                "Remove the size limits of missing frameworks: \(unused.joined(separator: ", ")).",
            )
        }
        var sizes: [LibrarySize] = []
        for artifact in manifest.artifacts {
            guard let limit = bytes[artifact.name] else {
                throw .invalidArtifact("Add a size limit for the framework \(artifact.name).")
            }
            let device = artifact.slices?.first { $0.identifier == "ios-arm64" }
            guard let size = device?.binaryBytes ?? artifact.binaryBytes else {
                throw .invalidArtifact("Record the device size of \(artifact.name).")
            }
            sizes.append(LibrarySize(name: artifact.name, bytes: size, limit: limit))
        }
        return sizes.sorted { ($1.bytes, $0.name) < ($0.bytes, $1.name) }
    }
}
