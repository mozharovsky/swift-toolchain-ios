import Foundation
import Testing
@testable import ToolchainSupport

/// Size limits that must notice a larger framework and a framework without a limit.
struct LibrarySizeLimitsTests {
    /// Reports a size at the limit as allowed and one byte more as too large.
    ///
    /// - Throws: The manifest fixture cannot be created, or the check fails.
    @Test func comparesEveryFramework() throws {
        let manifest = try ArtifactManifestTests.fixture()
        var bytes = Self.limits(for: manifest)
        bytes["SwiftCompilerBridge"] = 199
        let sizes = try LibrarySizeLimits(bytes: bytes).check(manifest)
        #expect(sizes.count == manifest.artifacts.count)
        #expect(sizes.filter(\.exceedsLimit).map(\.name) == ["SwiftCompilerBridge"])
    }

    /// Uses the device executable of a release with two platforms in either order.
    ///
    /// - Parameter deviceFirst: Whether the manifest lists the device before the simulator.
    /// - Throws: The manifest fixture cannot be created, or the check fails.
    @Test(arguments: [true, false])
    func readsDeviceSlice(deviceFirst: Bool) throws {
        let manifest = try ArtifactManifestTests.platformFixture { object in
            var artifacts = try #require(object["artifacts"] as? [[String: Any]])
            var slices = try #require(artifacts[0]["slices"] as? [[String: Any]])
            slices[0]["binaryBytes"] = 150
            slices[1]["binaryBytes"] = 900
            artifacts[0]["slices"] = deviceFirst ? slices : slices.reversed()
            object["artifacts"] = artifacts
        }
        let sizes = try LibrarySizeLimits(bytes: Self.limits(for: manifest)).check(manifest)
        #expect(sizes.last == LibrarySize(
            name: manifest.artifacts[0].name,
            bytes: 150,
            limit: 200,
        ))
    }

    /// A new framework must not enter a release without a limit.
    ///
    /// - Throws: The manifest fixture cannot be created.
    @Test func requiresLimitForEveryFramework() throws {
        let manifest = try ArtifactManifestTests.fixture()
        var bytes = Self.limits(for: manifest)
        bytes.removeValue(forKey: "SwiftMacros")
        #expect(throws: ToolchainError.self) {
            try LibrarySizeLimits(bytes: bytes).check(manifest)
        }
    }

    /// A limit for a framework that the release lacks would hide a renamed framework.
    ///
    /// - Throws: The manifest fixture cannot be created.
    @Test func rejectsUnusedLimit() throws {
        let manifest = try ArtifactManifestTests.fixture()
        var bytes = Self.limits(for: manifest)
        bytes["OtherMacros"] = 200
        #expect(throws: ToolchainError.self) {
            try LibrarySizeLimits(bytes: bytes).check(manifest)
        }
    }

    /// Checks that the file in the repository has the structure that the command reads.
    ///
    /// - Throws: The file cannot be read.
    @Test func loadsRepositoryLimits() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let limits = try LibrarySizeLimits
            .load(from: root.appending(path: "LibrarySizeLimits.json"))
        #expect(limits.bytes["SwiftCompilerBridge"] != nil)
    }

    /// Gives every framework of the fixture the limit that equals its size.
    ///
    /// - Parameter manifest: The manifest of the fixture.
    /// - Returns: The limits by framework name.
    private static func limits(for manifest: ArtifactManifest) -> [String: UInt64] {
        Dictionary(uniqueKeysWithValues: manifest.artifacts.map { ($0.name, 200) })
    }
}
