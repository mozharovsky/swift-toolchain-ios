#include "SwiftCompilerBridge.h"
#include <dispatch/dispatch.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

/// The stack size of the completion thread, which is the size of a process's main stack.
static const size_t stackSize = 8 * 1024 * 1024;

/// The most bytes of source that the tool reads.
enum { maximumSource = 1024 * 1024 };

/// The number of the tool's own arguments, which come before those of the frontend.
enum { toolArguments = 4 };

/// The arguments of main for the completion thread.
typedef struct {
  /// The number of values.
  int count;
  /// The tool's path, the input, the cursor, the cache directory, and the frontend arguments.
  char **values;
} Arguments;

/// Completes at the cursor and exits the process with the exit code of the result.
static void *complete(void *context) {
  const Arguments *arguments = context;
  static char source[maximumSource];
  FILE *file = fopen(arguments->values[1], "rb");
  if (!file) {
    fprintf(stderr, "The input cannot be read.\n");
    exit(1);
  }
  const size_t length = fread(source, 1, sizeof source, file);
  fclose(file);
  const SwiftCompilerCompletionRequest request = {
      .requestID = 1,
      .argumentCount = arguments->count - toolArguments,
      .arguments = (const char *const *)(arguments->values + toolArguments),
      .path = arguments->values[1],
      .source = source,
      .sourceLength = length,
      .offset = strtoul(arguments->values[2], NULL, 10),
      .maximumResults = 100000,
      .cacheDirectory = arguments->values[3],
  };
  SwiftCompilerResult result = swift_compiler_complete(&request);
  fwrite(result.message, 1, result.messageLength, stdout);
  fflush(stdout);
  swift_compiler_release(result.message);
  exit(result.exitCode);
}

/// Prints the completion document of one cursor so a script can run the packaged compiler.
///
/// The arguments are the input, the UTF-8 offset of the cursor, a directory for the module cache,
/// and the frontend arguments. Macros call back to the main queue, so the request runs on another
/// thread.
int main(int argc, char **argv) {
  if (argc <= toolArguments || swift_compiler_abi_version() != SWIFT_COMPILER_BRIDGE_ABI_VERSION) {
    fprintf(stderr,
            "Pass an input, a cursor, a cache directory, and frontend arguments to a bridge of "
            "this ABI version.\n");
    return 1;
  }
  static Arguments arguments;
  arguments = (Arguments){argc, argv};
  pthread_attr_t attributes;
  pthread_t thread;
  if (pthread_attr_init(&attributes) != 0 ||
      pthread_attr_setstacksize(&attributes, stackSize) != 0 ||
      pthread_create(&thread, &attributes, complete, &arguments) != 0) {
    fprintf(stderr, "The completion thread could not start.\n");
    return 1;
  }
  dispatch_main();
}
