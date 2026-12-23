#include "SwiftCompilerBridge.h"
#include <dispatch/dispatch.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

/// The stack size of the annotation thread, which is the size of a process's main stack.
static const size_t stackSize = 8 * 1024 * 1024;

/// The most bytes of source that the tool reads.
enum { maximumSource = 1024 * 1024 };

/// The arguments of main for the annotation thread.
typedef struct {
  /// The number of values.
  int count;
  /// The tool's path, the annotated input, and the frontend arguments.
  char **values;
} Arguments;

/// Annotates the input and exits the process with the exit code of the result.
static void *annotate(void *context) {
  const Arguments *arguments = context;
  static char source[maximumSource];
  FILE *file = fopen(arguments->values[1], "rb");
  if (!file) {
    fprintf(stderr, "The annotated input cannot be read.\n");
    exit(1);
  }
  const size_t length = fread(source, 1, sizeof source, file);
  fclose(file);
  const SwiftCompilerAnnotationRequest request = {
      .requestID = 1,
      .argumentCount = arguments->count - 2,
      .arguments = (const char *const *)(arguments->values + 2),
      .path = arguments->values[1],
      .source = source,
      .sourceLength = length,
  };
  SwiftCompilerResult result = swift_compiler_annotate(&request);
  fwrite(result.message, 1, result.messageLength, stdout);
  fflush(stdout);
  swift_compiler_release(result.message);
  exit(result.exitCode);
}

/// Prints the annotation document of one input so a script can run the packaged compiler.
///
/// The first argument names the input, and the others are the frontend arguments. Macros call back
/// to the main queue, so the request runs on another thread.
int main(int argc, char **argv) {
  if (argc < 3 || swift_compiler_abi_version() != SWIFT_COMPILER_BRIDGE_ABI_VERSION) {
    fprintf(stderr, "Pass an input and its frontend arguments to a bridge of this ABI version.\n");
    return 1;
  }
  static Arguments arguments;
  arguments = (Arguments){argc, argv};
  pthread_attr_t attributes;
  pthread_t thread;
  if (pthread_attr_init(&attributes) != 0 ||
      pthread_attr_setstacksize(&attributes, stackSize) != 0 ||
      pthread_create(&thread, &attributes, annotate, &arguments) != 0) {
    fprintf(stderr, "The annotation thread could not start.\n");
    return 1;
  }
  dispatch_main();
}
