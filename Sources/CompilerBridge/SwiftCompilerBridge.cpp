#include "SwiftCompilerBridge.h"
#include "CompilerBackend.h"
#include <algorithm>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <mutex>
#include <string>
#include <string_view>
#include <vector>

namespace {

/// LLVM and LLD retain global state, so all callers share one operation lock.
std::mutex operationMutex;

/// A native failure can invalidate more than the operation that first observed it.
bool sessionReusable = true;

/// Cancellation has its own lock so another thread can stop a completion or an annotation that
/// holds the operation lock.
std::mutex cancellationMutex;

/// The identifier of the completion or annotation that holds the operation lock, or zero when none
/// runs.
uint64_t runningRequest = 0;

/// The flag that the running request's compiler instance checks.
std::shared_ptr<std::atomic<bool>> runningCancellation;

/// Identifiers cancelled before their request took the operation lock, oldest first.
std::deque<uint64_t> pendingCancellations;

/// The number of early cancellations remembered, which bounds the cost of stale identifiers.
constexpr size_t rememberedCancellations = 64;

/// A completion or annotation document for an outcome that the backend never sees.
///
/// The error text is fixed ASCII without quotes, so it needs no JSON escaping.
std::string requestDocument(const char *status, const char *error) {
  return std::string("{\"schema\":1,\"status\":\"") + status + "\",\"error\":\"" + error + "\"}";
}

/// Registers a cancellable request that holds the operation lock, unless it was cancelled earlier.
///
/// \param identifier The request's nonzero identifier.
/// \returns The flag that the backend checks, or null when the identifier was cancelled before the
/// request started, which consumes that cancellation.
std::shared_ptr<std::atomic<bool>> beginCancellable(uint64_t identifier) {
  std::lock_guard<std::mutex> guard(cancellationMutex);
  auto pending = std::find(pendingCancellations.begin(), pendingCancellations.end(), identifier);
  if (pending != pendingCancellations.end()) {
    pendingCancellations.erase(pending);
    return nullptr;
  }
  runningRequest = identifier;
  runningCancellation = std::make_shared<std::atomic<bool>>(false);
  return runningCancellation;
}

/// Clears the running request after its backend returns.
void endCancellable() {
  std::lock_guard<std::mutex> guard(cancellationMutex);
  runningRequest = 0;
  runningCancellation.reset();
}

/// The C ABI never lets a caller borrow a backend string or diagnostic stream.
SwiftCompilerResult copyResult(const swift_toolchain::BackendResult &result) {
  auto *message = static_cast<char *>(std::malloc(result.message.size() + 1));
  if (message == nullptr) {
    sessionReusable = false;
    return {1, 0, nullptr, 0};
  }
  std::memcpy(message, result.message.data(), result.message.size());
  message[result.message.size()] = '\0';
  sessionReusable = sessionReusable && result.canRunAgain;
  return {result.exitCode, sessionReusable ? 1 : 0, message, result.message.size()};
}

/// The result of a completion or annotation after a native failure made the session unusable.
SwiftCompilerResult sessionFailure() {
  return copyResult(
      {1, false,
       requestDocument("failure", "The compiler session cannot be reused. Restart the process.")});
}

/// The embedding application must still provide valid readable pointer storage.
bool validArguments(int32_t count, const char *const *arguments) {
  if (count <= 0 || arguments == nullptr) {
    return false;
  }
  for (int32_t index = 0; index < count; ++index) {
    if (arguments[index] == nullptr) {
      return false;
    }
  }
  return true;
}

/// The compiler's arguments without the options that the bridge reads itself.
struct FrontendArguments {
  /// The remaining argument strings in their order, which the caller still owns.
  std::vector<const char *> values;
  /// The steps that the arguments turn on.
  swift_toolchain::ObjectiveCOptions options;
  /// The file for the references of a build, or null if the arguments name none.
  const char *referencesPath = nullptr;

  /// Separates the options of the bridge from validated arguments.
  FrontendArguments(int32_t count, const char *const *arguments) {
    for (int32_t index = 0; index < count; ++index) {
      if (std::strcmp(arguments[index], SWIFT_COMPILER_CHECK_OBJC_CALLS) == 0) {
        options.checksCalls = true;
      } else if (std::strncmp(arguments[index], SWIFT_COMPILER_OBJC_SELECTOR_PREFIX,
                              std::strlen(SWIFT_COMPILER_OBJC_SELECTOR_PREFIX)) == 0) {
        options.selectorPrefix =
            arguments[index] + std::strlen(SWIFT_COMPILER_OBJC_SELECTOR_PREFIX);
      } else if (std::strncmp(arguments[index], SWIFT_COMPILER_REFERENCES_PATH,
                              std::strlen(SWIFT_COMPILER_REFERENCES_PATH)) == 0) {
        referencesPath = arguments[index] + std::strlen(SWIFT_COMPILER_REFERENCES_PATH);
      } else {
        values.push_back(arguments[index]);
      }
    }
  }

  /// The number of remaining arguments.
  int32_t count() const {
    return static_cast<int32_t>(values.size());
  }

  /// Whether an identifier can start with the prefix for the selectors. No prefix is valid too.
  bool hasValidPrefix() const {
    if (options.selectorPrefix == nullptr) {
      return true;
    }
    const std::string_view prefix = options.selectorPrefix;
    const auto isLetter = [](char character) {
      return (character >= 'a' && character <= 'z') || (character >= 'A' && character <= 'Z') ||
             character == '_';
    };
    return !prefix.empty() && isLetter(prefix.front()) &&
           std::all_of(prefix.begin(), prefix.end(), [&](char character) {
             return isLetter(character) || (character >= '0' && character <= '9');
           });
  }

  /// Whether the path for the references can name a file. For a hyphen, LLVM writes to the standard
  /// output and then closes it for the whole process.
  bool hasValidReferencesPath() const {
    return referencesPath == nullptr || std::strcmp(referencesPath, "-") != 0;
  }
};

/// The message for a references path that stands for the standard output.
constexpr const char *invalidReferencesPath =
    "The value of " SWIFT_COMPILER_REFERENCES_PATH
    " must name a file. A hyphen stands for the standard output. Use `./-` for a file with this "
    "name.";

/// The message for a prefix that no identifier can start with.
constexpr const char *invalidPrefix =
    "The value of " SWIFT_COMPILER_OBJC_SELECTOR_PREFIX
    " must start with an ASCII letter or an underscore and contain only ASCII letters, digits, and "
    "underscores.";

/// The messages for a call without a compiler argument or another required value. A call that has
/// only options of the bridge gets them too, because the backends read the first argument.
constexpr const char *incompleteArguments = "The compiler argument list is incomplete.";
constexpr const char *incompleteCompletion = "The completion request is incomplete.";
constexpr const char *incompleteAnnotation = "The annotation request is incomplete.";

/// Every native operation receives the same validation, serialization, and lifetime policy.
template <typename Operation>
SwiftCompilerResult invoke(int32_t count, const char *const *arguments, Operation operation) {
  std::lock_guard<std::mutex> lock(operationMutex);
  if (!sessionReusable) {
    return copyResult({1, false, "The compiler session cannot be reused. Restart the process."});
  }
  if (!validArguments(count, arguments)) {
    return copyResult({1, true, incompleteArguments});
  }
  return copyResult(operation(count, arguments));
}

} // namespace

uint32_t swift_compiler_abi_version(void) noexcept {
  return SWIFT_COMPILER_BRIDGE_ABI_VERSION;
}

SwiftCompilerResult swift_compiler_frontend(int32_t count, const char *const *arguments) noexcept {
  return invoke(count, arguments, [](int32_t count, const char *const *arguments) {
    const FrontendArguments remaining(count, arguments);
    if (!remaining.hasValidPrefix()) {
      return swift_toolchain::BackendResult{1, true, invalidPrefix};
    }
    if (!remaining.hasValidReferencesPath()) {
      return swift_toolchain::BackendResult{1, true, invalidReferencesPath};
    }
    if (remaining.values.empty()) {
      return swift_toolchain::BackendResult{1, true, incompleteArguments};
    }
    return swift_toolchain::runFrontend(remaining.count(), remaining.values.data(),
                                        remaining.options, remaining.referencesPath);
  });
}

SwiftCompilerResult swift_compiler_autolink(int32_t count, const char *const *arguments) noexcept {
  return invoke(count, arguments, swift_toolchain::runAutolink);
}

SwiftCompilerResult swift_compiler_link(int32_t count, const char *const *arguments) noexcept {
  return invoke(count, arguments, swift_toolchain::runLinker);
}

SwiftCompilerResult
swift_compiler_complete(const SwiftCompilerCompletionRequest *request) noexcept {
  std::lock_guard<std::mutex> lock(operationMutex);
  if (!sessionReusable) {
    return sessionFailure();
  }
  if (request == nullptr || request->requestID == 0 ||
      !validArguments(request->argumentCount, request->arguments) || request->path == nullptr ||
      request->source == nullptr || request->offset > request->sourceLength ||
      request->maximumResults == 0) {
    return copyResult({1, true, requestDocument("failure", incompleteCompletion)});
  }
  const FrontendArguments arguments(request->argumentCount, request->arguments);
  if (arguments.values.empty()) {
    return copyResult({1, true, requestDocument("failure", incompleteCompletion)});
  }
  // A cursor inside a multibyte character would split the filter text and the replacement range.
  if (request->offset < request->sourceLength &&
      (static_cast<unsigned char>(request->source[request->offset]) & 0xC0) == 0x80) {
    return copyResult(
        {1, true,
         requestDocument("failure", "The completion offset is inside a UTF-8 character.")});
  }
  auto cancellation = beginCancellable(request->requestID);
  if (!cancellation) {
    return copyResult({SWIFT_COMPILER_COMPLETION_CANCELLED, true,
                       requestDocument("cancelled", "The completion request was cancelled.")});
  }
  const swift_toolchain::CompletionRequest backendRequest{
      arguments.count(),       arguments.values.data(), request->path,
      request->source,         request->sourceLength,   request->offset,
      request->maximumResults, request->cacheDirectory};
  auto result = swift_toolchain::runCompletion(backendRequest, cancellation);
  endCancellable();
  return copyResult(result);
}

SwiftCompilerResult
swift_compiler_annotate(const SwiftCompilerAnnotationRequest *request) noexcept {
  std::lock_guard<std::mutex> lock(operationMutex);
  if (!sessionReusable) {
    return sessionFailure();
  }
  if (request == nullptr || request->requestID == 0 ||
      !validArguments(request->argumentCount, request->arguments) || request->path == nullptr ||
      request->source == nullptr) {
    return copyResult({1, true, requestDocument("failure", incompleteAnnotation)});
  }
  const FrontendArguments arguments(request->argumentCount, request->arguments);
  if (!arguments.hasValidPrefix()) {
    return copyResult({1, true, requestDocument("failure", invalidPrefix)});
  }
  if (arguments.values.empty()) {
    return copyResult({1, true, requestDocument("failure", incompleteAnnotation)});
  }
  auto cancellation = beginCancellable(request->requestID);
  if (!cancellation) {
    return copyResult({SWIFT_COMPILER_COMPLETION_CANCELLED, true,
                       requestDocument("cancelled", "The annotation request was cancelled.")});
  }
  const swift_toolchain::AnnotationRequest backendRequest{
      arguments.count(), arguments.values.data(), request->path,
      request->source,   request->sourceLength,   arguments.options};
  auto result = swift_toolchain::runAnnotation(backendRequest, cancellation);
  endCancellable();
  return copyResult(result);
}

void swift_compiler_cancel_completion(uint64_t requestID) noexcept {
  if (requestID == 0) {
    return;
  }
  std::lock_guard<std::mutex> guard(cancellationMutex);
  if (requestID == runningRequest && runningCancellation) {
    runningCancellation->store(true);
    return;
  }
  if (std::find(pendingCancellations.begin(), pendingCancellations.end(), requestID) ==
      pendingCancellations.end()) {
    pendingCancellations.push_back(requestID);
    if (pendingCancellations.size() > rememberedCancellations) {
      pendingCancellations.pop_front();
    }
  }
}

void swift_compiler_reset_completion(void) noexcept {
  std::lock_guard<std::mutex> lock(operationMutex);
  swift_toolchain::resetCompletion();
}

void swift_compiler_release(char *message) noexcept {
  std::free(message);
}
