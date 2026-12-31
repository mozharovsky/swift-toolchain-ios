# ``ToolchainSupport``

ToolchainSupport validates build inputs and repository history before maintenance commands proceed.
Native compiler slices target arm64 iOS devices and Apple silicon simulators. Earlier releases also
contain a WASM SDK.

The configuration validator checks fixed source revisions and the SDK archive identity. It does not
download those sources or prove that a compiler build succeeds. Repository policy rejects generated
artifacts from Git's source inventory. Commit validation is shared by the local hook and CI.

## Topics

### Build inputs

- ``ToolchainConfiguration``
- ``UpstreamSource``
- ``SDKArchive``

### Consumer artifacts

- ``ArtifactManifest``
- ``CompilerArtifact``
- ``CompilerArtifactSlice``
- ``GuestBuiltins``
- ``GuestFoundation``
- ``LibrarySize``
- ``LibrarySizeLimits``
- ``LibrarySymbols``
- ``MacroBuildSupport``

### Repository checks

- ``CommitMessage``
- ``RepositoryPolicy``
- ``ToolchainError``
