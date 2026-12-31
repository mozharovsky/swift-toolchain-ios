package import Foundation

/// Consumer archive identities checked before a package can select a compiler release.
package struct ArtifactManifest: Codable, Equatable, Sendable {
    /// Unknown schemas require an explicit update to the consumer contract.
    package let schemaVersion: Int
    /// Framework bundle metadata uses the same three-part release version.
    package let version: String
    /// The C result layout must match the embedding package's compiled header.
    ///
    /// Version 2 adds semantic completion, version 3 adds semantic annotation, and version 4 adds
    /// the options for Objective-C methods. Version 5 adds the option for the references of a
    /// build. Version 6 removes the functions that link WebAssembly programs. Each version keeps
    /// the other operations unchanged.
    package let bridgeABI: Int
    /// The base device triple determines the deployment floor of both native environments.
    package let compilerHost: String
    /// Generated modules retain the target recorded in the source configuration.
    package let programTarget: String
    /// The producer records the original lock-file bytes independently of JSON formatting.
    package let configurationSHA256: String
    /// Consumers can identify the compiler's immediate-execution profile.
    package let frontendPatchSHA256: String
    /// The filesystem metadata patch identity, absent from releases before this profile existed.
    /// Artifact validation checks its checksum format before a consumer selects the release.
    package let filesystemMetadataPatchSHA256: String?
    /// The Swift restriction patch identity, absent from releases before the native profile.
    package let restrictedSwiftPatchSHA256: String?
    /// The LLVM restriction patch identity, present with the complete native profile record.
    package let restrictedLLVMPatchSHA256: String?
    /// The bundled macro policy identity, present with the complete native profile record.
    package let bundledMacroPatchSHA256: String?
    /// The WebAssembly stackification fix identity, present only in some releases whose compiler
    /// has a WebAssembly backend.
    ///
    /// Compilers with this patch keep both results of a multivalue instruction in locals, which
    /// makes `-mwide-arithmetic` overflow checks correct. Consumers can require it before they
    /// enable that target feature.
    package let webAssemblyStackifyPatchSHA256: String?
    /// The identity of the type checker fix for swapped labels in a tuple argument, absent from
    /// releases before the patch.
    ///
    /// Compilers without this patch crash on a call such as `add((b: 1, a: 2))`. Consumers that run
    /// the compiler in their own process can require it.
    package let tupleArgumentLabelsPatchSHA256: String?
    /// The identity of the optimizer fix for casts to an existential metatype, absent from releases
    /// before the patch.
    ///
    /// Optimizing compilers without this patch crash on a cast such as
    /// `Int.self as? any Hashable.Type`. Consumers that run the compiler in their own process can
    /// require it.
    package let existentialMetatypeConformancesPatchSHA256: String?
    /// The identity of the optimizer fix for casts of noncopyable types, absent from releases
    /// before the patch.
    ///
    /// Optimizing compilers without this patch accept a cast of a noncopyable type to a copyable
    /// existential metatype. Generic code can then copy a value that must have one owner.
    package let noncopyableTypeCastsPatchSHA256: String?
    /// The identity of the optimizer fix for forced casts of noncopyable types, absent from
    /// releases before the patch.
    ///
    /// Optimizing compilers without this patch crash on such a cast. Consumers that run the
    /// compiler in their own process can require it.
    package let noncopyableForcedCastsPatchSHA256: String?
    /// The identity of the debug information fix for inlined calls, absent from releases before the
    /// patch.
    ///
    /// Compilers without this patch can name the wrong file for a call that they inline into code
    /// after a `#sourceLocation` directive. Consumers that show the line of a failed program can
    /// require it.
    package let inlinedCallFilesPatchSHA256: String?
    /// The identity of the fix for `async` methods that Objective-C can call, absent from releases
    /// before the patch.
    ///
    /// Compilers without this patch crash on such a method if it runs on the actor of its caller
    /// and takes a value such as a `Date`. Consumers that run the compiler in their own process
    /// can require it.
    package let objectiveCAsyncThunksPatchSHA256: String?
    /// The identity of the fix for errors in closures of result builders, absent from releases
    /// before the patch.
    ///
    /// Compilers without this patch can crash instead of reporting an error, for example in a
    /// `#Preview` whose closure calls `print` before its view. Consumers that run the compiler in
    /// their own process can require it.
    package let resultBuilderClosureErrorsPatchSHA256: String?
    /// The identity of the optimizer fix for arguments that a call takes by address, absent from
    /// releases before the patch.
    ///
    /// Compilers without this patch can end the lifetime of such an argument during the call, for
    /// example if a program inserts a string into its own copy. Consumers that run optimized
    /// programs can require it.
    package let indirectGuaranteedArgumentsPatchSHA256: String?
    /// The identity of the change that keeps casts between generic Objective-C types, absent from
    /// releases before the patch.
    ///
    /// Compilers without this patch remove a cast that changes only the type arguments. Consumers
    /// that check casts through the functions of the Swift runtime can require it.
    package let objectiveCGenericCastsPatchSHA256: String?
    /// The identity of the fix for comparisons of `weak` and `unowned` members, absent from
    /// releases before the patch.
    ///
    /// Compilers without this patch end the process if two members of the same name have such types
    /// and the types differ, for example if a subclass declares an inherited `weak` property again.
    /// Consumers that run the compiler in their own process can require it.
    package let referenceStorageComparisonPatchSHA256: String?
    /// The identity of the change to Swift's completion results, absent from releases before the
    /// patch.
    ///
    /// Compilers without this patch never mark a completion row as unsafe. Editors that list only
    /// the names that strict memory safety allows can require it.
    package let completionResultsPatchSHA256: String?
    /// The identity of the fix for errors about missing members, absent from releases before the
    /// patch.
    ///
    /// Compilers without this patch report "failed to produce diagnostic for expression" for some
    /// of these errors. Consumers that show the compiler's errors to a user can require it.
    package let missingMemberErrorsPatchSHA256: String?
    /// The identity of the limits for the sizes of types, absent from releases before the patch.
    ///
    /// Compilers without this patch report no error for a type whose size they cannot represent.
    /// The code is then wrong, or the compiler ends the process. Consumers that compile code of
    /// other people can require it.
    package let typeSizeLimitsPatchSHA256: String?
    /// The identity of the frontend option `-type-size-limit`, absent from releases before the
    /// patch.
    ///
    /// Compilers without this patch reject the option as an unknown argument. Consumers that pass
    /// it must require this value.
    package let typeSizeLimitOptionPatchSHA256: String?
    /// The identity of the frontend option `-always-warn-deprecated-prefix`, absent from releases
    /// before the patch.
    ///
    /// Compilers without this patch reject the option as an unknown argument. Consumers that pass
    /// it must require this value.
    package let alwaysWarnDeprecatedPatchSHA256: String?
    /// The identity of the warnings for ranges that can change, absent from releases before the
    /// patch.
    ///
    /// Compilers without this patch ignore `@_semantics("swiftui.requires_constant_range")`.
    /// Consumers that show the compiler's warnings to a user can require it.
    package let constantRangeWarningsPatchSHA256: String?
    /// The identity of the errors for a function in `?:`, absent from releases before the patch.
    ///
    /// Without this patch, the compiler rejects `isActive ? open : nil` with an error that names
    /// no reason. Consumers that show the compiler's errors to a user can require it.
    package let ternaryFunctionErrorsPatchSHA256: String?
    /// The macro adapter preserves the upstream main-actor callback requirement.
    package let macroPatchSHA256: String
    /// The predicate string comparison patch identity, absent from releases without it.
    ///
    /// Foundation macros with this patch accept `localizedStandardContains(_:)`,
    /// `localizedCompare(_:)`, and `caseInsensitiveCompare(_:)` in predicates. Their expansions
    /// call builders that a library imported by the program must declare.
    package let predicateStringComparisonsPatchSHA256: String?
    /// The Foundation macro target patch identity, absent from releases without it.
    ///
    /// Foundation macros with this patch name Apple's `Foundation` in programs for Apple
    /// platforms. The macros of earlier releases always name `FoundationEssentials`, so they serve
    /// only WebAssembly programs.
    package let foundationMacroTargetPatchSHA256: String?
    /// The Observation source path patch identity, absent from releases without it.
    ///
    /// With this patch, the compiler reports an error in a property observer of an `@Observable`
    /// class at the path of its file. The macros of earlier releases name the module and the file
    /// name, so consumers cannot match the error to a path. The first release with the patch can
    /// name a wrong line, and its patch has another digest.
    package let observationSourcePathsPatchSHA256: String?
    /// Source publication can pin the packaging code independently of upstream compiler revisions.
    package let producerRevision: String
    /// Local candidates remain distinguishable from artifacts assembled from committed producer
    /// code.
    package let producerHasUncommittedChanges: Bool
    /// The selected notice inventory is part of the consumer release identity.
    package let noticesSHA256: String
    /// Native main-queue routing is tracked independently of the upstream macro entry rename.
    package let macroAdapterSHA256: String
    /// The compiler identity and version that built the native libraries, such as
    /// `AppleClang 21.0.0.21000123`.
    ///
    /// Releases before the compiler was recorded omit it. Consumers can compare it when two
    /// releases differ in size or behavior without a source change.
    package let nativeCompiler: String?
    /// The optimized compiler-rt builtins archive in the WASM SDK of a release.
    ///
    /// Only earlier releases contain that SDK. The first of them omit the record, because they have
    /// the unoptimized archive.
    package let guestBuiltins: GuestBuiltins?
    /// The patched FoundationEssentials archive in the WASM SDK of a release.
    ///
    /// Only earlier releases contain that SDK. The first of them omit the record, because they have
    /// the original archive, where the current locale is always `en_001`.
    package let guestFoundation: GuestFoundation?
    /// Complete source and SDK identities remain available after archives leave the build tree.
    package let inputs: ToolchainConfiguration
    /// Native macro build inputs remain outside the application's SwiftPM product.
    package let macroBuildSupport: MacroBuildSupport
    /// The names of the functions in the stripped frameworks, for reading crash reports.
    ///
    /// Earlier releases omit the record, and their compiler bridge still contains the names.
    package let librarySymbols: LibrarySymbols?
    /// Each framework remains replaceable behind the consumer's single product.
    package let artifacts: [CompilerArtifact]

    /// Loads validated release metadata without executing code or inspecting archive bytes.
    ///
    /// - Parameter url: The local artifact manifest to decode and validate.
    /// - Returns: The manifest with its input and archive contracts checked.
    /// - Throws: ``ToolchainError`` when file reading or decoding fails.
    ///   Invalid metadata also throws.
    package static func load(from url: URL) throws(ToolchainError) -> Self {
        let manifest: Self
        do {
            manifest = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        } catch {
            throw .unreadableFile("Read a valid artifact manifest at \(url.path). \(error)")
        }
        try manifest.validate()
        return manifest
    }

    /// Validates release identities before a consumer resolves binary targets.
    ///
    /// A native profile record supplies every restriction patch identity together. Earlier
    /// manifests can omit the complete record without claiming those restrictions. A guest
    /// builtins record must name compiler-rt at the pinned llvm-project revision, a release build,
    /// and a compiler built from that revision. A guest Foundation record must name the pinned
    /// swift-foundation revision and Swift release.
    ///
    /// A release whose inputs pin swift-foundation must contain the `FoundationMacros` framework.
    /// Earlier releases pin no such source and omit the framework. An identity of a Foundation
    /// macro patch requires that framework.
    ///
    /// - Throws: ``ToolchainError`` when required components are missing, identities are invalid,
    ///   or schema and platform metadata is inconsistent.
    package func validate() throws(ToolchainError) {
        guard [1, 2].contains(schemaVersion), (1 ... 6).contains(bridgeABI) else {
            throw .invalidArtifact("Use artifact schema 1 or 2 and compiler bridge ABI 1 to 6.")
        }
        guard version.range(of: #"^[0-9]+\.[0-9]+\.[0-9]+$"#, options: .regularExpression) != nil
        else {
            throw .invalidArtifact("Use three numeric artifact version components.")
        }
        try inputs.validate()
        guard compilerHost == inputs.compilerHost, programTarget == inputs.programTarget else {
            throw .invalidArtifact("Match artifact platforms to their recorded build inputs.")
        }
        guard producerRevision.range(of: #"^[a-f0-9]{40}$"#, options: .regularExpression) != nil
        else {
            throw .invalidArtifact("Record a full producer commit identity.")
        }
        for checksum in [
            configurationSHA256,
            frontendPatchSHA256,
            macroPatchSHA256,
            noticesSHA256,
            macroAdapterSHA256,
        ] {
            try CompilerArtifact.validateChecksum(checksum)
        }
        try macroBuildSupport.validate()
        try librarySymbols?.validate()
        if let nativeCompiler,
           nativeCompiler.range(
               of: #"^AppleClang [0-9]+(\.[0-9]+)*$"#,
               options: .regularExpression,
           ) == nil {
            throw .invalidArtifact("Record the native compiler as AppleClang and its version.")
        }
        if let filesystemMetadataPatchSHA256 {
            try CompilerArtifact.validateChecksum(filesystemMetadataPatchSHA256)
        }
        if let webAssemblyStackifyPatchSHA256 {
            try CompilerArtifact.validateChecksum(webAssemblyStackifyPatchSHA256)
        }
        if let tupleArgumentLabelsPatchSHA256 {
            try CompilerArtifact.validateChecksum(tupleArgumentLabelsPatchSHA256)
        }
        if let existentialMetatypeConformancesPatchSHA256 {
            try CompilerArtifact.validateChecksum(existentialMetatypeConformancesPatchSHA256)
        }
        if let noncopyableTypeCastsPatchSHA256 {
            try CompilerArtifact.validateChecksum(noncopyableTypeCastsPatchSHA256)
        }
        if let noncopyableForcedCastsPatchSHA256 {
            try CompilerArtifact.validateChecksum(noncopyableForcedCastsPatchSHA256)
        }
        if let inlinedCallFilesPatchSHA256 {
            try CompilerArtifact.validateChecksum(inlinedCallFilesPatchSHA256)
        }
        if let objectiveCAsyncThunksPatchSHA256 {
            try CompilerArtifact.validateChecksum(objectiveCAsyncThunksPatchSHA256)
        }
        if let resultBuilderClosureErrorsPatchSHA256 {
            try CompilerArtifact.validateChecksum(resultBuilderClosureErrorsPatchSHA256)
        }
        if let indirectGuaranteedArgumentsPatchSHA256 {
            try CompilerArtifact.validateChecksum(indirectGuaranteedArgumentsPatchSHA256)
        }
        if let objectiveCGenericCastsPatchSHA256 {
            try CompilerArtifact.validateChecksum(objectiveCGenericCastsPatchSHA256)
        }
        if let referenceStorageComparisonPatchSHA256 {
            try CompilerArtifact.validateChecksum(referenceStorageComparisonPatchSHA256)
        }
        if let completionResultsPatchSHA256 {
            try CompilerArtifact.validateChecksum(completionResultsPatchSHA256)
        }
        if let missingMemberErrorsPatchSHA256 {
            try CompilerArtifact.validateChecksum(missingMemberErrorsPatchSHA256)
        }
        if let typeSizeLimitsPatchSHA256 {
            try CompilerArtifact.validateChecksum(typeSizeLimitsPatchSHA256)
        }
        if let typeSizeLimitOptionPatchSHA256 {
            try CompilerArtifact.validateChecksum(typeSizeLimitOptionPatchSHA256)
        }
        if let alwaysWarnDeprecatedPatchSHA256 {
            try CompilerArtifact.validateChecksum(alwaysWarnDeprecatedPatchSHA256)
        }
        if let constantRangeWarningsPatchSHA256 {
            try CompilerArtifact.validateChecksum(constantRangeWarningsPatchSHA256)
        }
        if let ternaryFunctionErrorsPatchSHA256 {
            try CompilerArtifact.validateChecksum(ternaryFunctionErrorsPatchSHA256)
        }
        if let predicateStringComparisonsPatchSHA256 {
            try CompilerArtifact.validateChecksum(predicateStringComparisonsPatchSHA256)
        }
        if let foundationMacroTargetPatchSHA256 {
            try CompilerArtifact.validateChecksum(foundationMacroTargetPatchSHA256)
        }
        if let observationSourcePathsPatchSHA256 {
            try CompilerArtifact.validateChecksum(observationSourcePathsPatchSHA256)
        }
        try guestBuiltins?.validate(inputs: inputs)
        try guestFoundation?.validate(inputs: inputs)
        let profileIdentities = [
            restrictedSwiftPatchSHA256,
            restrictedLLVMPatchSHA256,
            bundledMacroPatchSHA256,
        ]
        let suppliedIdentities = profileIdentities.compactMap(\.self)
        let hasCompleteProfile = suppliedIdentities.count == profileIdentities.count
        guard suppliedIdentities.isEmpty || hasCompleteProfile else {
            throw .invalidArtifact("Record every native profile patch identity together.")
        }
        for checksum in suppliedIdentities {
            try CompilerArtifact.validateChecksum(checksum)
        }
        let names = artifacts.map(\.name)
        guard Set(names).count == names.count else {
            throw .invalidArtifact("Artifact names must be unique.")
        }
        let required = [
            "SwiftCompilerBridge",
            "SwiftInProcPluginServer",
            "_CompilerSwiftLibraryPluginProvider",
            "ObservationMacros",
            "SwiftMacros",
        ]
        guard Set(required).isSubset(of: Set(names)) else {
            throw .invalidArtifact(
                "Include the compiler, macro server, and standard macro libraries.",
            )
        }
        // Releases before the Foundation macros neither pin swift-foundation nor ship the plugin.
        let pinsFoundation = inputs.sources.contains { $0.name == "swift-foundation" }
        guard !pinsFoundation || names.contains("FoundationMacros") else {
            throw .invalidArtifact("Include the Foundation macros built from swift-foundation.")
        }
        let foundationPatches = [
            predicateStringComparisonsPatchSHA256,
            foundationMacroTargetPatchSHA256,
        ]
        guard foundationPatches.allSatisfy({ $0 == nil }) || names.contains("FoundationMacros")
        else {
            throw .invalidArtifact("Record the macro patches only with the Foundation macros.")
        }
        for artifact in artifacts {
            try artifact.validate()
            if schemaVersion == 2 {
                guard let slices = artifact.slices,
                      Set(slices.map(\.identifier)) == ["ios-arm64", "ios-arm64-simulator"],
                      slices.allSatisfy({ slice in
                          slice.compilerHost == compilerHost
                              + (slice.identifier == "ios-arm64-simulator" ? "-simulator" : "")
                      }) else {
                    throw .invalidArtifact(
                        "Every framework must contain matching device and simulator slices.",
                    )
                }
            } else if artifact.slices != nil {
                throw .invalidArtifact("Platform slices require artifact schema 2.")
            }
        }
    }
}
