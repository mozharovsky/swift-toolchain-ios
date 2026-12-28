#ifndef SWIFT_COMPILER_REFERENCES_H
#define SWIFT_COMPILER_REFERENCES_H

#include "swift/Frontend/Frontend.h"
#include "swift/IDE/CodeCompletionResult.h"
#include "llvm/ADT/StringRef.h"
#include "llvm/Support/JSON.h"
#include <vector>

namespace swift_toolchain {

/// One named reference in a source file.
struct Reference {
  /// The UTF-8 byte offset of the name in the file.
  unsigned offset;
  /// The name's length in bytes.
  unsigned length;
  /// The kind of the referenced declaration.
  swift::ide::CodeCompletionDeclKind kind;
  /// The module that declares the referenced declaration.
  swift::ModuleDecl *module;
};

/// Lists the named references of a type-checked file in walking order.
///
/// An annotation and a build both call this function, so they agree on every name.
///
/// \param file The file. The function leaves out the references in its macro expansions.
std::vector<Reference> collectReferences(swift::SourceFile &file);

/// Writes references as the attribute `references` of the current JSON object.
///
/// \param json The writer inside the object.
/// \param references The references in the order of the array.
/// \param mainModule The module of the program. Its declarations have `project` set.
void writeReferences(llvm::json::OStream &json, const std::vector<Reference> &references,
                     const swift::ModuleDecl *mainModule);

/// Writes the references of the type-checked source files of the program into a JSON file.
///
/// They are the primary files, or every file if the build has no primary file.
///
/// If the file cannot be written, it does not exist after the call. The caller of the bridge reads
/// a missing file as no result, and the build goes on.
///
/// \param instance An instance after performSema(). It can have errors.
/// \param path The path of the JSON file.
void writeModuleReferences(swift::CompilerInstance &instance, llvm::StringRef path);

} // namespace swift_toolchain

#endif
