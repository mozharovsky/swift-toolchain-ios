#include "CompilerBackend.h"
#include "ObjectiveCChecks.h"
#include "ObjectiveCNames.h"
#include "References.h"
#include "swift/AST/DiagnosticEngine.h"
#include "swift/Basic/InitializeSwiftModules.h"
#include "swift/Basic/LLVMInitialize.h"
#include "swift/Frontend/Frontend.h"
#include "swift/Frontend/PrintingDiagnosticConsumer.h"
#include "swift/FrontendTool/FrontendTool.h"
#include "llvm/Support/raw_ostream.h"
#include <mutex>
#include <utility>

namespace {

/// LLVM locates the containing image without requiring an executable on the filesystem.
char imageAnchor;

/// A process-wide registration gate for Swift AST classes and optimizer passes.
std::once_flag swiftModuleInitialization;

/// The frontend observer keeps the diagnostic consumer alive throughout compilation.
class DiagnosticCapture : public swift::FrontendObserver {
  /// The diagnostic engine borrows this consumer after frontend setup completes.
  swift::PrintingDiagnosticConsumer consumer;
  /// The steps between the type check and SILGen.
  swift_toolchain::ObjectiveCOptions options;
  /// The file for the references of the program, or null.
  const char *referencesPath;

public:
  /// The caller owns the destination stream and the path until performFrontend returns.
  DiagnosticCapture(llvm::raw_ostream &stream, swift_toolchain::ObjectiveCOptions options,
                    const char *referencesPath)
      : consumer(stream), options(options), referencesPath(referencesPath) {}

  /// Setup diagnostics emitted before this callback can still reach standard error.
  void configuredCompiler(swift::CompilerInstance &instance) override {
    instance.getDiags().addConsumer(consumer);
  }

  /// An error of these steps stops the frontend before SILGen, as an error of the type check does.
  void performedSemanticAnalysis(swift::CompilerInstance &instance) override {
    if (referencesPath) {
      swift_toolchain::writeModuleReferences(instance, referencesPath);
    }
    if (options.checksCalls) {
      swift_toolchain::checkObjectiveCCalls(instance);
    }
    if (options.selectorPrefix) {
      swift_toolchain::renameObjectiveCMethods(instance, options.selectorPrefix);
    }
  }
};

} // namespace

void swift_toolchain::prepareNativeCompiler() {
  INITIALIZE_LLVM();
  std::call_once(swiftModuleInitialization, initializeSwiftModules);
}

swift_toolchain::BackendResult swift_toolchain::runFrontend(int32_t count,
                                                            const char *const *arguments,
                                                            const ObjectiveCOptions &options,
                                                            const char *referencesPath) {
  prepareNativeCompiler();
  std::string message;
  llvm::raw_string_ostream stream(message);
  DiagnosticCapture capture(stream, options, referencesPath);
  const int result = swift::performFrontend({arguments, static_cast<size_t>(count)},
                                            "swift-compiler", &imageAnchor, &capture);
  return {result, true, std::move(message)};
}
