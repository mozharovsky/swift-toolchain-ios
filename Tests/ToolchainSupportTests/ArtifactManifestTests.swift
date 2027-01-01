import Foundation
import Testing
@testable import ToolchainSupport

/// Release-record checks reject path changes and identity mismatches before consumers select
/// binaries.
struct ArtifactManifestTests {
    /// A complete metadata fixture passes without requiring native artifacts on the test machine.
    @Test func acceptsCompleteManifest() throws {
        try Self.fixture().validate()
    }

    /// Archive paths cannot escape their release directory or select another framework's ZIP.
    @Test(arguments: ["../SwiftCompilerBridge.zip", "/tmp/SwiftCompilerBridge.zip", "Another.zip"])
    func rejectsArchivePaths(archive: String) throws {
        let artifact = CompilerArtifact(
            name: "SwiftCompilerBridge", archive: archive,
            checksum: String(repeating: "a", count: 64), archiveBytes: 20,
            binaryChecksum: String(repeating: "b", count: 64), binaryBytes: 30, slices: nil,
        )
        #expect(throws: ToolchainError.self) { try artifact.validate() }
    }

    /// The frameworks and the sources they were built from must name the same compiler host.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsHostMismatch() throws {
        let manifest = try Self
            .modified { object in object["compilerHost"] = "arm64-apple-ios17.0" }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets the size check read a release that still records a WebAssembly target and its SDK.
    ///
    /// The values are not valid, because nothing reads them.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func ignoresRecordsOfRemovedParts() throws {
        let manifest = try Self.modified { object in
            object["programTarget"] = "wasm32-unknown-wasip1"
            for key in ["guestBuiltins", "guestFoundation"] {
                object[key] = ["path": "library.a"]
            }
            object["webAssemblyStackifyPatchSHA256"] = "unused"
            var inputs = try #require(object["inputs"] as? [String: Any])
            inputs["programTarget"] = "wasm32-unknown-wasip1"
            inputs["sdk"] = ["version": "unused"]
            object["inputs"] = inputs
        }
        try manifest.validate()
    }

    /// Duplicate names would make binary-target selection depend on record order.
    @Test func rejectsDuplicateArtifacts() throws {
        let manifest = try Self.modified { object in
            var artifacts = try #require(object["artifacts"] as? [[String: Any]])
            try artifacts.append(#require(artifacts.first))
            object["artifacts"] = artifacts
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// A complete compiler release must include its macro transport.
    @Test func rejectsMissingServer() throws {
        let manifest = try Self.modified { object in
            let artifacts = try #require(object["artifacts"] as? [[String: Any]])
            object["artifacts"] = artifacts
                .filter { $0["name"] as? String != "SwiftInProcPluginServer" }
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// A release that pins swift-foundation cannot omit the Foundation macros built from it.
    @Test func rejectsMissingFoundationMacros() throws {
        let manifest = try Self.modified { object in
            let artifacts = try #require(object["artifacts"] as? [[String: Any]])
            object["artifacts"] = artifacts.filter { $0["name"] as? String != "FoundationMacros" }
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Releases before the Foundation macros remain valid because their inputs omit the source.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyFoundationMacros() throws {
        let manifest = try Self.modified { object in
            for key in Self.foundationMacroPatches {
                object.removeValue(forKey: key)
            }
            var inputs = try #require(object["inputs"] as? [String: Any])
            let sources = try #require(inputs["sources"] as? [[String: Any]])
            inputs["sources"] = sources.filter { $0["name"] as? String != "swift-foundation" }
            object["inputs"] = inputs
            let artifacts = try #require(object["artifacts"] as? [[String: Any]])
            object["artifacts"] = artifacts.filter { $0["name"] as? String != "FoundationMacros" }
        }
        #expect(!manifest.artifacts.contains { $0.name == "FoundationMacros" })
        try manifest.validate()
    }

    /// Digests with the right length still fail when they contain non-hexadecimal bytes.
    @Test func rejectsInvalidDigest() throws {
        let manifest = try Self.modified { object in object["macroPatchSHA256"] = String(
            repeating: "z",
            count: 64,
        ) }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Earlier release manifests remain readable without claiming the newer filesystem profile.
    @Test func acceptsLegacyFilesystemMetadata() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "filesystemMetadataPatchSHA256")
        }
        #expect(manifest.filesystemMetadataPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Reads releases that predate the tuple label patch without claiming the fix.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyTupleArgumentLabelsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "tupleArgumentLabelsPatchSHA256")
        }
        #expect(manifest.tupleArgumentLabelsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Rejects a tuple label patch identity that is not a complete SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidTupleArgumentLabelsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["tupleArgumentLabelsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Reads releases that predate the existential metatype patch without claiming the fix, so
    /// consumers can tell which compilers crash on these casts.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyExistentialMetatypeConformancesPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "existentialMetatypeConformancesPatchSHA256")
        }
        #expect(manifest.existentialMetatypeConformancesPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Rejects an existential metatype patch identity that is not a complete SHA-256 digest, so
    /// consumers never take a malformed value for the fix.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidExistentialMetatypeConformancesPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["existentialMetatypeConformancesPatchSHA256"] = String(
                repeating: "g", count: 64,
            )
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Reads releases that predate a patch for casts of noncopyable types without claiming the
    /// fix.
    ///
    /// - Parameter key: The manifest key of the patch.
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test(arguments: ["noncopyableTypeCastsPatchSHA256", "noncopyableForcedCastsPatchSHA256"])
    func acceptsLegacyNoncopyableCastPatches(key: String) throws {
        let manifest = try Self.modified { object in object.removeValue(forKey: key) }
        #expect(
            (manifest.noncopyableTypeCastsPatchSHA256 == nil)
                == (key == "noncopyableTypeCastsPatchSHA256"),
        )
        #expect(
            (manifest.noncopyableForcedCastsPatchSHA256 == nil)
                == (key == "noncopyableForcedCastsPatchSHA256"),
        )
        try manifest.validate()
    }

    /// Rejects an identity of these patches that is not a complete SHA-256 digest.
    ///
    /// - Parameter key: The manifest key of the patch.
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test(arguments: ["noncopyableTypeCastsPatchSHA256", "noncopyableForcedCastsPatchSHA256"])
    func rejectsInvalidNoncopyableCastPatchDigest(key: String) throws {
        let manifest = try Self.modified { object in
            object[key] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Reads releases that predate the patch for the files of inlined calls without claiming the
    /// fix.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyInlinedCallFilesPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "inlinedCallFilesPatchSHA256")
        }
        #expect(manifest.inlinedCallFilesPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Rejects an identity of this patch that is not a complete SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidInlinedCallFilesPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["inlinedCallFilesPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Reads releases that predate the patch for `async` Objective-C methods without claiming the
    /// fix.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyObjectiveCAsyncThunksPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "objectiveCAsyncThunksPatchSHA256")
        }
        #expect(manifest.objectiveCAsyncThunksPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Rejects an identity of this patch that is not a complete SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidObjectiveCAsyncThunksPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["objectiveCAsyncThunksPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases that predate the patch for errors in closures
    /// of result builders, without claiming the fix.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyResultBuilderClosureErrorsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "resultBuilderClosureErrorsPatchSHA256")
        }
        #expect(manifest.resultBuilderClosureErrorsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidResultBuilderClosureErrorsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["resultBuilderClosureErrorsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases that predate the patch for arguments that a
    /// call takes by address, without claiming the fix.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyIndirectGuaranteedArgumentsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "indirectGuaranteedArgumentsPatchSHA256")
        }
        #expect(manifest.indirectGuaranteedArgumentsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidIndirectGuaranteedArgumentsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["indirectGuaranteedArgumentsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases that predate the patch for casts between
    /// generic Objective-C types, without claiming the change.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyObjectiveCGenericCastsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "objectiveCGenericCastsPatchSHA256")
        }
        #expect(manifest.objectiveCGenericCastsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidObjectiveCGenericCastsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["objectiveCGenericCastsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases that predate the patch for comparisons of
    /// `weak` and `unowned` members, without claiming the fix.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyReferenceStorageComparisonPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "referenceStorageComparisonPatchSHA256")
        }
        #expect(manifest.referenceStorageComparisonPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidReferenceStorageComparisonPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["referenceStorageComparisonPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases that predate the patch for completion results,
    /// without claiming that their rows carry `unsafe`.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyCompletionResultsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "completionResultsPatchSHA256")
        }
        #expect(manifest.completionResultsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidCompletionResultsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["completionResultsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases that predate the patch for errors about
    /// missing members, without claiming the fix.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyMissingMemberErrorsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "missingMemberErrorsPatchSHA256")
        }
        #expect(manifest.missingMemberErrorsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidMissingMemberErrorsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["missingMemberErrorsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases that predate the patch for the sizes of types,
    /// without claiming the limits.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyTypeSizeLimitsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "typeSizeLimitsPatchSHA256")
        }
        #expect(manifest.typeSizeLimitsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidTypeSizeLimitsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["typeSizeLimitsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases that predate the option for the sizes of
    /// types, without claiming the option.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyTypeSizeLimitOptionPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "typeSizeLimitOptionPatchSHA256")
        }
        #expect(manifest.typeSizeLimitOptionPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidTypeSizeLimitOptionPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["typeSizeLimitOptionPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases that predate the option for deprecation
    /// warnings, without claiming the option.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyAlwaysWarnDeprecatedPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "alwaysWarnDeprecatedPatchSHA256")
        }
        #expect(manifest.alwaysWarnDeprecatedPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidAlwaysWarnDeprecatedPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["alwaysWarnDeprecatedPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases that predate the warnings for ranges that
    /// can change, without claiming them.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyConstantRangeWarningsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "constantRangeWarningsPatchSHA256")
        }
        #expect(manifest.constantRangeWarningsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidConstantRangeWarningsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["constantRangeWarningsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases that predate the errors for a function in
    /// `?:`, without claiming them.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyTernaryFunctionErrorsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "ternaryFunctionErrorsPatchSHA256")
        }
        #expect(manifest.ternaryFunctionErrorsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidTernaryFunctionErrorsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["ternaryFunctionErrorsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases without the errors that suggest converting
    /// integers.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyNumberConversionErrorsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "numberConversionErrorsPatchSHA256")
        }
        #expect(manifest.numberConversionErrorsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidNumberConversionErrorsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["numberConversionErrorsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases without the sizes of stack arguments.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyStackArgumentSizesPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "stackArgumentSizesPatchSHA256")
        }
        #expect(manifest.stackArgumentSizesPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidStackArgumentSizesPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["stackArgumentSizesPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Lets `verify-artifact-manifest` read releases without the rule for objects with a written
    /// deinit.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyStackObjectsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "stackObjectsPatchSHA256")
        }
        #expect(manifest.stackObjectsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Makes `verify-artifact-manifest` reject an identity of this patch that is not a complete
    /// SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidStackObjectsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["stackObjectsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// The manifest keys of the patches of the Foundation macros.
    private static let foundationMacroPatches = [
        "predicateStringComparisonsPatchSHA256", "foundationMacroTargetPatchSHA256",
    ]

    /// Reads releases without the patches of the Foundation macros.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyFoundationMacroPatches() throws {
        let manifest = try Self.modified { object in
            for key in Self.foundationMacroPatches {
                object.removeValue(forKey: key)
            }
        }
        #expect(manifest.predicateStringComparisonsPatchSHA256 == nil)
        #expect(manifest.foundationMacroTargetPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Rejects a macro patch identity that is not a SHA-256 digest or that describes a release
    /// without the Foundation macros.
    ///
    /// - Parameters:
    ///   - key: The manifest key of the patch. The fixture then holds no other macro patch.
    ///   - fault: The digest or framework inventory change applied to the fixture.
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test(arguments: foundationMacroPatches, ["digest", "framework"])
    func rejectsInvalidFoundationMacroPatch(_ key: String, _ fault: String) throws {
        let manifest = try Self.modified { object in
            for other in Self.foundationMacroPatches where other != key {
                object.removeValue(forKey: other)
            }
            if fault == "digest" {
                object[key] = "invalid"
            } else {
                var inputs = try #require(object["inputs"] as? [String: Any])
                let sources = try #require(inputs["sources"] as? [[String: Any]])
                inputs["sources"] = sources.filter { $0["name"] as? String != "swift-foundation" }
                object["inputs"] = inputs
                let artifacts = try #require(object["artifacts"] as? [[String: Any]])
                object["artifacts"] = artifacts
                    .filter { $0["name"] as? String != "FoundationMacros" }
            }
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Reads releases that predate the Observation source path patch without claiming the fix.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyObservationSourcePathsPatch() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "observationSourcePathsPatchSHA256")
        }
        #expect(manifest.observationSourcePathsPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Rejects an Observation source path patch identity that is not a complete SHA-256 digest.
    ///
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test func rejectsInvalidObservationSourcePathsPatchDigest() throws {
        let manifest = try Self.modified { object in
            object["observationSourcePathsPatchSHA256"] = String(repeating: "g", count: 64)
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// A present filesystem patch identity must use the same checksum format as other inputs.
    @Test func rejectsInvalidFilesystemMetadataDigest() throws {
        let manifest = try Self.modified { object in
            object["filesystemMetadataPatchSHA256"] = "invalid"
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Accepts every bridge ABI version and rejects one that no consumer header defines.
    ///
    /// - Parameter version: A bridge ABI version.
    /// - Throws: Fixture loading or JSON conversion fails, or a supported version fails validation.
    @Test(arguments: [1, 2, 3, 4, 5, 6, 7, 0])
    func checksBridgeABI(version: Int) throws {
        let manifest = try Self.modified { object in object["bridgeABI"] = version }
        if (1 ... 6).contains(version) {
            try manifest.validate()
        } else {
            #expect(throws: ToolchainError.self) { try manifest.validate() }
        }
    }

    /// Reads releases that predate the native compiler record, so `verify-artifact-manifest`
    /// keeps accepting alpha releases that consumers already pin.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyNativeCompiler() throws {
        let manifest = try Self.modified { object in object.removeValue(forKey: "nativeCompiler") }
        #expect(manifest.nativeCompiler == nil)
        try manifest.validate()
    }

    /// Rejects a compiler record that does not name the selected Xcode's clang and its version,
    /// so `verify-artifact-manifest` fails before a consumer selects such a release. Every
    /// version component must be numeric.
    ///
    /// - Parameter compiler: A malformed or foreign compiler record.
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test(arguments: [
        "", "Clang 21.0.0", "AppleClang", "AppleClang 21.0.0\nGNU", "AppleClang .",
        "AppleClang 21..0", "AppleClang 21.",
    ])
    func rejectsInvalidNativeCompiler(compiler: String) throws {
        let manifest = try Self.modified { object in object["nativeCompiler"] = compiler }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Reads earlier manifests without inferring native restrictions from absent metadata.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyNativeProfile() throws {
        let manifest = try Self.modified { object in
            object.removeValue(forKey: "restrictedSwiftPatchSHA256")
            object.removeValue(forKey: "restrictedLLVMPatchSHA256")
            object.removeValue(forKey: "bundledMacroPatchSHA256")
        }
        #expect(manifest.restrictedSwiftPatchSHA256 == nil)
        #expect(manifest.restrictedLLVMPatchSHA256 == nil)
        #expect(manifest.bundledMacroPatchSHA256 == nil)
        try manifest.validate()
    }

    /// Rejects partial native profile claims before a consumer can resolve their archives.
    ///
    /// - Parameter field: The omitted member of the complete profile identity record.
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test(arguments: [
        "restrictedSwiftPatchSHA256", "restrictedLLVMPatchSHA256", "bundledMacroPatchSHA256",
    ])
    func rejectsIncompleteNativeProfile(_ field: String) throws {
        let manifest = try Self.modified { object in object.removeValue(forKey: field) }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Applies checksum validation to each member of a complete native profile record.
    ///
    /// - Parameter field: The profile identity whose digest is replaced with invalid text.
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test(arguments: [
        "restrictedSwiftPatchSHA256", "restrictedLLVMPatchSHA256", "bundledMacroPatchSHA256",
    ])
    func rejectsInvalidNativeProfileDigest(_ field: String) throws {
        let manifest = try Self.modified { object in object[field] = "invalid" }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Preserves every native profile identity through the manifest's public Codable contract.
    ///
    /// - Throws: Fixture loading, encoding, or decoding fails.
    @Test func preservesNativeProfileIdentities() throws {
        let original = try Self.fixture()
        let restored = try JSONDecoder().decode(
            ArtifactManifest.self, from: JSONEncoder().encode(original),
        )
        #expect(restored.restrictedSwiftPatchSHA256 == original.restrictedSwiftPatchSHA256)
        #expect(restored.restrictedLLVMPatchSHA256 == original.restrictedLLVMPatchSHA256)
        #expect(restored.bundledMacroPatchSHA256 == original.bundledMacroPatchSHA256)
        #expect(
            restored.tupleArgumentLabelsPatchSHA256 == original.tupleArgumentLabelsPatchSHA256,
        )
        #expect(
            restored.existentialMetatypeConformancesPatchSHA256
                == original.existentialMetatypeConformancesPatchSHA256,
        )
        #expect(
            restored.noncopyableTypeCastsPatchSHA256 == original.noncopyableTypeCastsPatchSHA256,
        )
        #expect(
            restored.noncopyableForcedCastsPatchSHA256
                == original.noncopyableForcedCastsPatchSHA256,
        )
        #expect(restored.inlinedCallFilesPatchSHA256 == original.inlinedCallFilesPatchSHA256)
        #expect(
            restored.objectiveCAsyncThunksPatchSHA256 == original.objectiveCAsyncThunksPatchSHA256,
        )
        #expect(
            restored.resultBuilderClosureErrorsPatchSHA256
                == original.resultBuilderClosureErrorsPatchSHA256,
        )
        #expect(
            restored.indirectGuaranteedArgumentsPatchSHA256
                == original.indirectGuaranteedArgumentsPatchSHA256,
        )
        #expect(
            restored.objectiveCGenericCastsPatchSHA256
                == original.objectiveCGenericCastsPatchSHA256,
        )
        #expect(
            restored.referenceStorageComparisonPatchSHA256
                == original.referenceStorageComparisonPatchSHA256,
        )
        #expect(restored.completionResultsPatchSHA256 == original.completionResultsPatchSHA256)
        #expect(restored.missingMemberErrorsPatchSHA256 == original.missingMemberErrorsPatchSHA256)
        #expect(restored.typeSizeLimitsPatchSHA256 == original.typeSizeLimitsPatchSHA256)
        #expect(restored.typeSizeLimitOptionPatchSHA256 == original.typeSizeLimitOptionPatchSHA256)
        #expect(
            restored.alwaysWarnDeprecatedPatchSHA256 == original.alwaysWarnDeprecatedPatchSHA256)
        #expect(
            restored.constantRangeWarningsPatchSHA256 == original.constantRangeWarningsPatchSHA256)
        #expect(
            restored.ternaryFunctionErrorsPatchSHA256 == original.ternaryFunctionErrorsPatchSHA256)
        #expect(
            restored.numberConversionErrorsPatchSHA256
                == original.numberConversionErrorsPatchSHA256)
        #expect(restored.stackArgumentSizesPatchSHA256 == original.stackArgumentSizesPatchSHA256)
        #expect(restored.stackObjectsPatchSHA256 == original.stackObjectsPatchSHA256)
    }

    /// Development inputs must not select another archive or omit its transfer and integrity
    /// identity.
    @Test(arguments: ["archive", "size", "checksum"])
    func rejectsInvalidMacroBuildSupport(_ field: String) throws {
        let manifest = try Self.modified { object in
            var support = try #require(object["macroBuildSupport"] as? [String: Any])
            switch field {
            case "archive": support["archive"] = "../Other.zip"
            case "size": support["archiveBytes"] = 0
            default: support["checksum"] = "invalid"
            }
            object["macroBuildSupport"] = support
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Reads releases that contain the names of their functions in the frameworks.
    ///
    /// - Throws: Fixture loading or JSON conversion fails, or decoded metadata is invalid.
    @Test func acceptsLegacyLibrarySymbols() throws {
        let manifest = try Self.modified { object in object.removeValue(forKey: "librarySymbols") }
        #expect(manifest.librarySymbols == nil)
        try manifest.validate()
    }

    /// The symbols must have a complete identity, because nobody needs them before a crash report.
    ///
    /// - Parameter field: The field with an invalid value.
    /// - Throws: Fixture loading or JSON conversion fails.
    @Test(arguments: ["archive", "archiveBytes", "checksum"])
    func rejectsInvalidLibrarySymbols(_ field: String) throws {
        let manifest = try Self.modified { object in
            var symbols = try #require(object["librarySymbols"] as? [String: Any])
            symbols[field] = field == "archiveBytes" ? 0 : "invalid"
            object["librarySymbols"] = symbols
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Both arm64 environments retain independent executable identities in the release contract.
    ///
    /// - Throws: Fixture conversion or validation fails.
    @Test func acceptsDeviceAndSimulatorSlices() throws {
        let manifest = try Self.platformFixture()
        try manifest.validate()
        let restored = try JSONDecoder().decode(
            ArtifactManifest.self, from: JSONEncoder().encode(manifest),
        )
        #expect(restored == manifest)
    }

    /// A missing or mislabeled native environment must fail before binary-target selection.
    ///
    /// - Parameter fault: The invalid platform metadata applied to the first framework.
    /// - Throws: Fixture conversion fails.
    @Test(arguments: ["missing", "duplicate", "host", "checksum", "legacy"])
    func rejectsInvalidPlatformSlices(_ fault: String) throws {
        let manifest = try Self.platformFixture { object in
            var artifacts = try #require(object["artifacts"] as? [[String: Any]])
            var slices = try #require(artifacts[0]["slices"] as? [[String: Any]])
            switch fault {
            case "missing": slices.removeLast()
            case "duplicate": slices[1] = slices[0]
            case "host": slices[1]["compilerHost"] = "arm64-apple-ios18.0"
            case "checksum": slices[1]["binaryChecksum"] = "invalid"
            default: artifacts[0]["binaryBytes"] = 100
            }
            artifacts[0]["slices"] = slices
            object["artifacts"] = artifacts
        }
        #expect(throws: ToolchainError.self) { try manifest.validate() }
    }

    /// Builds schema 2 data through the same JSON boundary used by release consumers.
    ///
    /// - Parameter edit: An optional mutation applied after converting every framework.
    /// - Returns: The decoded manifest, which may intentionally contain invalid metadata.
    /// - Throws: Fixture conversion or the requested mutation fails.
    static func platformFixture(
        _ edit: (inout [String: Any]) throws -> Void = { _ in },
    ) throws -> ArtifactManifest {
        try modified { object in
            object["schemaVersion"] = 2
            var artifacts = try #require(object["artifacts"] as? [[String: Any]])
            for index in artifacts.indices {
                artifacts[index].removeValue(forKey: "binaryChecksum")
                artifacts[index].removeValue(forKey: "binaryBytes")
                artifacts[index]["slices"] = ["", "-simulator"].map { suffix in
                    [
                        "identifier": "ios-arm64" + suffix,
                        "compilerHost": "arm64-apple-ios18.0" + suffix,
                        "binaryChecksum": String(repeating: "e", count: 64),
                        "binaryBytes": 200,
                    ] as [String: Any]
                }
            }
            object["artifacts"] = artifacts
            try edit(&object)
        }
    }

    /// Fixture mutation preserves the decoder boundary used by release manifest consumers.
    private static func modified(_ edit: (inout [String: Any]) throws -> Void) throws
        -> ArtifactManifest {
        let data = try JSONEncoder().encode(fixture())
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        try edit(&object)
        return try JSONDecoder().decode(
            ArtifactManifest.self,
            from: JSONSerialization.data(withJSONObject: object),
        )
    }

    /// Current pinned inputs prevent fixture data from silently diverging from supported compiler
    /// releases.
    static func fixture() throws -> ArtifactManifest {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let inputs = try ToolchainConfiguration
            .load(from: root.appending(path: "Toolchain.lock.json"))
        let names = [
            "SwiftCompilerBridge",
            "SwiftInProcPluginServer",
            "_CompilerSwiftLibraryPluginProvider",
            "ObservationMacros",
            "SwiftMacros",
            "FoundationMacros",
        ]
        return ArtifactManifest(
            schemaVersion: 1, version: "0.1.0", bridgeABI: 1,
            compilerHost: inputs.compilerHost,
            configurationSHA256: String(repeating: "a", count: 64),
            frontendPatchSHA256: String(repeating: "b", count: 64),
            filesystemMetadataPatchSHA256: String(repeating: "c", count: 64),
            restrictedSwiftPatchSHA256: String(repeating: "d", count: 64),
            restrictedLLVMPatchSHA256: String(repeating: "e", count: 64),
            bundledMacroPatchSHA256: String(repeating: "f", count: 64),
            tupleArgumentLabelsPatchSHA256: String(repeating: "b", count: 64),
            existentialMetatypeConformancesPatchSHA256: String(repeating: "f", count: 64),
            noncopyableTypeCastsPatchSHA256: String(repeating: "1", count: 64),
            noncopyableForcedCastsPatchSHA256: String(repeating: "2", count: 64),
            inlinedCallFilesPatchSHA256: String(repeating: "4", count: 64),
            objectiveCAsyncThunksPatchSHA256: String(repeating: "5", count: 64),
            resultBuilderClosureErrorsPatchSHA256: String(repeating: "6", count: 64),
            indirectGuaranteedArgumentsPatchSHA256: String(repeating: "7", count: 64),
            objectiveCGenericCastsPatchSHA256: String(repeating: "8", count: 64),
            referenceStorageComparisonPatchSHA256: String(repeating: "9", count: 64),
            completionResultsPatchSHA256: String(repeating: "0", count: 64),
            missingMemberErrorsPatchSHA256: String(repeating: "b", count: 64),
            typeSizeLimitsPatchSHA256: String(repeating: "c", count: 64),
            typeSizeLimitOptionPatchSHA256: String(repeating: "d", count: 64),
            alwaysWarnDeprecatedPatchSHA256: String(repeating: "b", count: 64),
            constantRangeWarningsPatchSHA256: String(repeating: "e", count: 64),
            ternaryFunctionErrorsPatchSHA256: String(repeating: "f", count: 64),
            numberConversionErrorsPatchSHA256: String(repeating: "8", count: 64),
            stackArgumentSizesPatchSHA256: String(repeating: "9", count: 64),
            stackObjectsPatchSHA256: String(repeating: "70", count: 32),
            macroPatchSHA256: String(repeating: "c", count: 64),
            predicateStringComparisonsPatchSHA256: String(repeating: "d", count: 64),
            foundationMacroTargetPatchSHA256: String(repeating: "e", count: 64),
            observationSourcePathsPatchSHA256: String(repeating: "3", count: 64),
            producerRevision: String(repeating: "a", count: 40),
            producerHasUncommittedChanges: false,
            noticesSHA256: String(repeating: "b", count: 64), macroAdapterSHA256: String(
                repeating: "c",
                count: 64,
            ), nativeCompiler: "AppleClang 21.0.0.21000123",
            inputs: inputs,
            macroBuildSupport: MacroBuildSupport(
                archive: "MacroBuildSupport.zip",
                checksum: String(repeating: "f", count: 64),
                archiveBytes: 100,
            ),
            librarySymbols: LibrarySymbols(
                archive: "LibrarySymbols.zip",
                checksum: String(repeating: "a", count: 64),
                archiveBytes: 100,
            ),
            artifacts: names.map { name in
                CompilerArtifact(
                    name: name,
                    archive: "\(name).zip",
                    checksum: String(repeating: "d", count: 64),
                    archiveBytes: 100,
                    binaryChecksum: String(repeating: "e", count: 64),
                    binaryBytes: 200, slices: nil,
                )
            },
        )
    }
}
