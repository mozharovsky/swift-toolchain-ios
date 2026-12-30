#include "References.h"
#include "SemanticSupport.h"
#include "swift/AST/ASTContext.h"
#include "swift/AST/Module.h"
#include "swift/AST/SourceFile.h"
#include "swift/Basic/SourceManager.h"
#include "swift/IDE/SourceEntityWalker.h"
#include "swift/Parse/Lexer.h"
#include "swift/Subsystems.h"
#include "llvm/Support/FileSystem.h"
#include "llvm/Support/raw_ostream.h"
#include <string>
#include <system_error>
#include <utility>

namespace {

using swift_toolchain::Reference;

/// Whether a reference's text starts like an identifier, which excludes operators and brackets.
///
/// Editors color names, and SourceKit also reports operator functions and subscript brackets.
bool isNameStart(unsigned char byte) {
  return byte == '_' || byte == '$' || byte == '`' || byte >= 0x80 ||
         (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z');
}

/// Collects the named references of a type-checked file, following SourceKit's semantic annotator.
///
/// Implicit references, `self`, unavailable declarations, and the `nil` literal that a pattern
/// turns into `Optional.none` are left out, as SourceKit does. A reference to an initializer
/// through its type's name reports the type.
class ReferenceCollector : public swift::SourceEntityWalker {
public:
  /// Creates a collector for the references inside one buffer.
  ///
  /// \param sourceManager The compiler instance's source manager.
  /// \param buffer The primary file's buffer. References in macro expansions are left out.
  ReferenceCollector(swift::SourceManager &sourceManager, unsigned buffer)
      : sourceManager(sourceManager), buffer(buffer) {}

  /// The references in walking order.
  std::vector<Reference> references;

  /// Records a reference to a declaration.
  bool visitDeclReference(swift::ValueDecl *decl, swift::SourceRange range,
                          swift::TypeDecl *constructorType, swift::ExtensionDecl *, swift::Type,
                          swift::ReferenceMetaData data) override {
    if (data.isImplicit || decl->isUnavailable()) {
      return true;
    }
    auto &context = decl->getASTContext();
    if (llvm::isa<swift::VarDecl>(decl) && decl->hasName() && decl->getName() == context.Id_self) {
      return true;
    }
    const auto characters = swift::Lexer::getCharSourceRangeFromSourceRange(sourceManager, range);
    if (!characters.isValid() ||
        sourceManager.findBufferContainingLoc(characters.getStart()) != buffer) {
      return true;
    }
    const llvm::StringRef text = sourceManager.extractText(characters, buffer);
    if (text.empty() || !isNameStart(static_cast<unsigned char>(text.front())) ||
        (decl == context.getOptionalNoneDecl() && text == "nil")) {
      return true;
    }
    if (constructorType) {
      decl = constructorType;
    }
    const auto kind = swift::ide::ContextFreeCodeCompletionResult::getCodeCompletionDeclKind(decl);
    references.push_back({sourceManager.getLocOffsetInBuffer(characters.getStart(), buffer),
                          characters.getByteLength(), kind, decl->getModuleContext()});
    return true;
  }

private:
  /// The source manager that resolves reference locations.
  swift::SourceManager &sourceManager;
  /// The primary file's buffer.
  unsigned buffer;
};

} // namespace

std::vector<Reference> swift_toolchain::collectReferences(swift::SourceFile &file) {
  ReferenceCollector collector(file.getASTContext().SourceMgr, file.getBufferID());
  collector.walk(file);
  return std::move(collector.references);
}

void swift_toolchain::writeReferences(llvm::json::OStream &json,
                                      const std::vector<Reference> &references,
                                      const swift::ModuleDecl *mainModule) {
  json.attributeArray("references", [&] {
    for (const Reference &reference : references) {
      json.object([&] {
        json.attribute("offset", static_cast<int64_t>(reference.offset));
        json.attribute("length", static_cast<int64_t>(reference.length));
        json.attribute("kind", declarationKindName(reference.kind));
        json.attribute("module", reference.module->getName().str());
        json.attribute("project", reference.module == mainModule);
      });
    }
  });
}

void swift_toolchain::writeModuleReferences(swift::CompilerInstance &instance,
                                            llvm::StringRef path) {
  swift::ModuleDecl *mainModule = instance.getMainModule();
  // With primary files, the function bodies in the other files have no types.
  std::vector<swift::SourceFile *> files = instance.getPrimarySourceFiles().vec();
  if (files.empty()) {
    for (swift::FileUnit *unit : mainModule->getFiles()) {
      if (auto *file = llvm::dyn_cast<swift::SourceFile>(unit)) {
        files.push_back(file);
      }
    }
  }
  // The walk can need these requests, and the frontend registers them only for some options.
  swift::registerIDERequestFunctions(instance.getASTContext().evaluator);
  std::string document;
  llvm::raw_string_ostream text(document);
  llvm::json::OStream json(text);
  json.object([&] {
    json.attribute("schema", 1);
    json.attribute("module", mainModule->getName().str());
    json.attributeArray("files", [&] {
      for (swift::SourceFile *file : files) {
        json.object([&] {
          json.attribute("path", file->getFilename());
          writeReferences(json, collectReferences(*file), mainModule);
        });
      }
    });
  });
  json.flush();
  // The file appears only after every walk, so a crash in a walk leaves no part of it.
  std::error_code error;
  llvm::raw_fd_ostream stream(path, error, llvm::sys::fs::OF_None);
  if (error) {
    return;
  }
  stream << text.str();
  stream.close();
  if (stream.has_error()) {
    // An unchecked error of the stream ends the process.
    stream.clear_error();
    llvm::sys::fs::remove(path);
  }
}
