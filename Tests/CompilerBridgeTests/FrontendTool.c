#include "SwiftCompilerBridge.h"
#include <stdio.h>

/// Passes its arguments to swift_compiler_frontend so a script can run the packaged compiler.
///
/// The checks of packaged compilers run this tool in an iOS Simulator. The tool prints the
/// frontend's captured diagnostics to standard error and exits with the frontend's exit code.
int main(int argc, char **argv) {
  if (swift_compiler_abi_version() != SWIFT_COMPILER_BRIDGE_ABI_VERSION) {
    fprintf(stderr, "The compiler bridge reports a different ABI version.\n");
    return 1;
  }
  SwiftCompilerResult result = swift_compiler_frontend(argc - 1, (const char *const *)(argv + 1));
  if (result.messageLength > 0) {
    fwrite(result.message, 1, result.messageLength, stderr);
  }
  swift_compiler_release(result.message);
  return result.exitCode;
}
