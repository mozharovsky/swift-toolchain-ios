/// The archive with the function names that packaging removes from the frameworks.
///
/// It has one dSYM for each framework and platform. With them, a person reads a crash report of an
/// application that embeds the frameworks.
package struct LibrarySymbols: Codable, Equatable, Sendable {
    /// The basename of the archive, which is not a framework of the consumer's package.
    package let archive: String
    /// The SHA-256 digest of the archive. The manifest check reads only its form, and
    /// `VerifyArtifacts.cmake` compares it with the file.
    package let checksum: String
    /// The size of the archive. An application does not contain it.
    package let archiveBytes: UInt64

    /// Checks the record for ``ArtifactManifest/validate()`` without reading the archive.
    ///
    /// - Throws: ``ToolchainError`` if the record names another archive, an empty one, or an
    ///   invalid digest.
    package func validate() throws(ToolchainError) {
        guard archive == "LibrarySymbols.zip", archiveBytes > 0 else {
            throw .invalidArtifact("Record the named library symbols archive and its size.")
        }
        try CompilerArtifact.validateChecksum(checksum)
    }
}
