#include "ObjectiveCChecks.h"
#include "SemanticSupport.h"
#include "swift/AST/ASTContext.h"
#include "swift/AST/ASTWalker.h"
#include "swift/AST/Attr.h"
#include "swift/AST/Decl.h"
#include "swift/AST/DiagnosticEngine.h"
#include "swift/AST/DiagnosticsCommon.h"
#include "swift/AST/Expr.h"
#include "swift/AST/Module.h"
#include "swift/AST/SourceFile.h"
#include "swift/AST/Types.h"
#include "swift/Basic/SourceManager.h"
#include "swift/Frontend/Frontend.h"
#include "llvm/ADT/STLExtras.h"
#include "llvm/Support/raw_ostream.h"
#include <set>
#include <string>
#include <utility>
#include <vector>

namespace {

/// One use of a member that the check refuses.
struct MemberUse {
  /// The location of the member's name or of the subscript, possibly in a macro expansion.
  swift::SourceLoc location;
  /// The member that the type checker selected.
  const swift::ValueDecl *member;
  /// Whether the base has the type AnyObject. Otherwise the member is an asynchronous requirement.
  bool throughAnyObject;
};

/// Collects the refused member uses.
///
/// The walk visits macro arguments and expansions, so it can find one use several times.
class MemberUseCollector : public swift::ASTWalker {
public:
  /// The refused member uses in walking order.
  std::vector<MemberUse> uses;

  PreWalkResult<swift::Expr *> walkToExprPre(swift::Expr *expression) override {
    if (const auto *lookup = llvm::dyn_cast<swift::DynamicLookupExpr>(expression)) {
      recordUse(*lookup);
    }
    return Action::Continue(expression);
  }

  PreWalkAction walkToDeclPre(swift::Decl *declaration) override {
    // The walk itself does not reach the declarations that an attached macro adds as peers.
    if (declaration->getAttrs().hasAttribute<swift::CustomAttr>()) {
      declaration->visitAuxiliaryDecls([this](swift::Decl *peer) { peer->walk(*this); },
                                       /*visitFreestandingExpanded=*/false);
    }
    return Action::Continue();
  }

private:
  /// Records a member use through AnyObject or of an asynchronous requirement.
  void recordUse(const swift::DynamicLookupExpr &lookup) {
    const swift::ValueDecl *member = lookup.getMember().getDecl();
    swift::Type base = lookup.getBase()->getType();
    if (!member || !base) {
      return;
    }
    base = base->getRValueType();
    if (const auto *metatype = base->getAs<swift::AnyMetatypeType>()) {
      base = metatype->getInstanceType();
    }
    // The type checker opens the existential, so the base has an archetype that prints as
    // AnyObject.
    if (const auto *opened = base->getAs<swift::ExistentialArchetypeType>()) {
      base = opened->getExistentialType();
    }
    if (base->isAnyObject()) {
      uses.push_back({lookup.getLoc(), member, true});
      return;
    }
    const auto *function = llvm::dyn_cast<swift::AbstractFunctionDecl>(member);
    if (function && function->hasAsync()) {
      uses.push_back({lookup.getLoc(), member, false});
    }
  }
};

/// Reports the refused member uses.
///
/// A macro can copy the code that it is attached to. A use in an expansion is left out if the code
/// that uses the macro has a use of the same member. Each text is reported once for a place.
void reportUses(const std::vector<MemberUse> &uses, swift::CompilerInstance &instance) {
  const swift::SourceManager &sourceManager = instance.getSourceMgr();
  std::set<std::pair<const void *, std::string>> reported;
  std::vector<MemberUse> written;
  llvm::copy_if(uses, std::back_inserter(written), [&](const MemberUse &use) {
    return !swift_toolchain::programPlace(sourceManager, use.location).macroCode.isValid();
  });
  for (const MemberUse &use : uses) {
    const auto place = swift_toolchain::programPlace(sourceManager, use.location);
    if (place.macroCode.isValid() && llvm::any_of(written, [&](const MemberUse &other) {
          return other.member == use.member && other.location.isValid() &&
                 sourceManager.rangeContainsTokenLoc(place.macroCode, other.location);
        })) {
      continue;
    }
    std::string message;
    llvm::raw_string_ostream stream(message);
    stream << '\'' << use.member->getName() << '\'';
    if (use.throughAnyObject) {
      stream << " cannot be used through 'AnyObject' because the call does not check its types; "
                "cast the value to its class first, for example with 'as?'";
    } else {
      stream << " is optional and asynchronous, and the compiler cannot call such a requirement; "
                "remove 'optional' or use a completion handler";
    }
    stream.flush();
    if (reported.insert({place.location.getOpaquePointerValue(), message}).second) {
      instance.getDiags().diagnose(place.location, swift::diag::bridged_error, message);
    }
  }
}

} // namespace

void swift_toolchain::checkObjectiveCCalls(swift::CompilerInstance &instance) {
  if (instance.getASTContext().hadError()) {
    return;
  }
  // Only the primary files have type-checked bodies, if there are any.
  MemberUseCollector collector;
  const auto primaryFiles = instance.getPrimarySourceFiles();
  if (primaryFiles.empty()) {
    for (auto *unit : instance.getMainModule()->getFiles()) {
      if (auto *file = llvm::dyn_cast<swift::SourceFile>(unit)) {
        file->walk(collector);
      }
    }
  }
  for (auto *file : primaryFiles) {
    file->walk(collector);
  }
  reportUses(collector.uses, instance);
}
