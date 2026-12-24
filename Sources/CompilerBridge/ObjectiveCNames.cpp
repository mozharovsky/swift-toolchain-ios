#include "ObjectiveCNames.h"
#include "SemanticSupport.h"
#include "swift/AST/ASTContext.h"
#include "swift/AST/ASTMangler.h"
#include "swift/AST/ASTWalker.h"
#include "swift/AST/Attr.h"
#include "swift/AST/ClangModuleLoader.h"
#include "swift/AST/Decl.h"
#include "swift/AST/DiagnosticEngine.h"
#include "swift/AST/DiagnosticsCommon.h"
#include "swift/AST/Module.h"
#include "swift/AST/ProtocolConformance.h"
#include "swift/AST/SourceFile.h"
#include "swift/AST/Types.h"
#include "swift/Frontend/Frontend.h"
#include "clang/AST/ASTContext.h"
#include "clang/AST/DeclObjC.h"
#include "llvm/ADT/DenseMap.h"
#include "llvm/ADT/EquivalenceClasses.h"
#include "llvm/ADT/STLExtras.h"
#include "llvm/ADT/SmallPtrSet.h"
#include "llvm/ADT/SmallVector.h"
#include "llvm/ADT/StringExtras.h"
#include "llvm/Support/SHA256.h"
#include "llvm/Support/raw_ostream.h"
#include <optional>
#include <string>
#include <utility>
#include <vector>

namespace {

using Method = swift::AbstractFunctionDecl;

/// Whether a file of the program declares a declaration.
bool isInProgram(const swift::Decl *declaration) {
  return declaration->getDeclContext()->getParentSourceFile() != nullptr;
}

/// Whether the program or another module that is not part of an SDK declares a declaration.
bool isOutsideSDK(const swift::Decl *declaration) {
  return !declaration->hasClangNode() && !declaration->getModuleContext()->isNonUserModule();
}

/// Whether a class or one of its superclasses belongs to an SDK.
bool hasImportedAncestor(const swift::ClassDecl *type) {
  for (; type; type = type->getSuperclassDecl()) {
    if (!isOutsideSDK(type)) {
      return true;
    }
  }
  return false;
}

/// Adds a method, or the getter and the setter of a property or subscript, to a list.
void append(swift::ValueDecl *member, llvm::SmallVectorImpl<Method *> &methods) {
  if (auto *function = llvm::dyn_cast<Method>(member)) {
    methods.push_back(function);
  } else if (auto *storage = llvm::dyn_cast<swift::AbstractStorageDecl>(member)) {
    for (const auto kind : {swift::AccessorKind::Get, swift::AccessorKind::Set}) {
      if (auto *accessor = storage->getOpaqueAccessor(kind)) {
        methods.push_back(accessor);
      }
    }
  }
}

/// Collects the program's Objective-C methods and the types and extensions that declare them.
class MethodCollector : public swift::ASTWalker {
public:
  /// Creates a collector.
  ///
  /// \param onlyTypes Whether the walk collects no methods and leaves out function bodies and
  /// initial values, which can also declare classes.
  explicit MethodCollector(bool onlyTypes) : onlyTypes(onlyTypes) {}

  /// The methods and accessors with a selector, in source order.
  llvm::SmallVector<Method *, 32> methods;
  /// The classes, Objective-C protocols, and extensions of classes, in source order.
  std::vector<swift::IterableDeclContext *> contexts;

  PreWalkAction walkToDeclPre(swift::Decl *declaration) override {
    auto *context = llvm::dyn_cast<swift::IterableDeclContext>(declaration);
    const auto *protocol = llvm::dyn_cast<swift::ProtocolDecl>(declaration);
    if (context && (declaration->getInnermostDeclContext()->getSelfClassDecl() ||
                    (protocol && protocol->isObjC()))) {
      contexts.push_back(context);
      if (!onlyTypes) {
        addMethods(*context);
      }
    }
    // The walk itself does not reach the declarations that an attached macro adds as peers.
    if (declaration->getAttrs().hasAttribute<swift::CustomAttr>()) {
      declaration->visitAuxiliaryDecls([this](swift::Decl *peer) { peer->walk(*this); },
                                       /*visitFreestandingExpanded=*/false);
    }
    return Action::SkipNodeIf(onlyTypes && llvm::isa<Method>(declaration));
  }

  PreWalkResult<swift::Stmt *> walkToStmtPre(swift::Stmt *statement) override {
    return Action::SkipNodeIf(onlyTypes, statement);
  }

  PreWalkResult<swift::Expr *> walkToExprPre(swift::Expr *expression) override {
    return Action::SkipNodeIf(onlyTypes, expression);
  }

private:
  /// Whether the walk leaves out methods, function bodies, and initial values.
  bool onlyTypes;

  /// Adds the methods and accessors of a type or an extension.
  void addMethods(const swift::IterableDeclContext &context) {
    // This list also holds the members that the compiler and macros add.
    for (auto *member : context.getAllMembers()) {
      auto *value = llvm::dyn_cast<swift::ValueDecl>(member);
      if (value && !llvm::isa<swift::AccessorDecl, swift::DestructorDecl>(value) &&
          llvm::isa<Method, swift::AbstractStorageDecl>(value) && value->isObjC() &&
          !value->isInvalid()) {
        append(value, methods);
      }
    }
  }
};

/// The type of a method without its self parameter, isolation, and `@Sendable`.
swift::Type comparableType(const Method *method) {
  const auto *type = method->getInterfaceType()->getAs<swift::AnyFunctionType>();
  const swift::Type function = type ? type->getResult() : swift::Type();
  return function ? function->stripConcurrency(/*recurse=*/true, /*dropGlobalActor=*/true,
                                               /*dropIsolation=*/true)
                  : function;
}

/// Whether a caller that knows one method passes and reads the types of another one.
///
/// One level of optional can differ in each parameter and in the result, because a nil is not a
/// value of another type.
///
/// \param first The first method.
/// \param second The second method, which can be a requirement of a protocol.
/// \param self The class that stands for `Self` in both.
bool haveFittingTypes(const Method *first, const Method *second, swift::Type self) {
  const auto typeOf = [&](const Method *method) {
    const swift::Type type = comparableType(method);
    const auto *protocol = method->getDeclContext()->getSelfProtocolDecl();
    if (!type || !protocol) {
      return type;
    }
    const swift::Type parameter = protocol->getSelfInterfaceType();
    return type.transformRec([&](swift::TypeBase *part) -> std::optional<swift::Type> {
      return part->isEqual(parameter) ? std::optional<swift::Type>(self) : std::nullopt;
    });
  };
  const swift::Type types[] = {typeOf(first), typeOf(second)};
  const auto *left = types[0] ? types[0]->getAs<swift::AnyFunctionType>() : nullptr;
  const auto *right = types[1] ? types[1]->getAs<swift::AnyFunctionType>() : nullptr;
  if (!left || !right || left->isAsync() != right->isAsync() ||
      left->isThrowing() != right->isThrowing() || left->getNumParams() != right->getNumParams()) {
    return false;
  }
  const auto fit = [&](swift::Type one, swift::Type other) {
    return one->replaceDynamicSelfType(self)->lookThroughSingleOptionalType()->isEqual(
        other->replaceDynamicSelfType(self)->lookThroughSingleOptionalType());
  };
  return llvm::all_of(llvm::zip_equal(left->getParams(), right->getParams()),
                      [&](const auto &pair) {
                        const auto &[one, other] = pair;
                        return one.isInOut() == other.isInOut() &&
                               fit(one.getPlainType(), other.getPlainType());
                      }) &&
         fit(left->getResult(), right->getResult());
}

/// Whether a method is a requirement of an SDK protocol.
bool isSDKRequirement(const Method *method) {
  return method->getDeclContext()->getSelfProtocolDecl() && !isOutsideSDK(method);
}

/// A class that adopts a protocol without a method for one of its optional requirements.
struct MissingMethod {
  /// The requirement, or its getter.
  Method *requirement;
  /// The conformance of the class.
  const swift::NormalProtocolConformance *conformance;
};

/// The methods that have to share one selector.
class SelectorGroups {
public:
  /// Creates groups that hold no method.
  explicit SelectorGroups(const swift::ASTContext &context) : context(context) {}

  /// The groups. Imported methods are members too.
  llvm::EquivalenceClasses<Method *> groups;

  /// The first place in the program that connects two methods, by the methods of its group.
  std::vector<std::pair<Method *, swift::SourceLoc>> connections;

  /// The optional requirements that classes below an imported class do not implement. The protocols
  /// are outside the SDK.
  std::vector<MissingMethod> missing;

  /// The protocols outside the SDK for which an error depends on the classes of other files.
  llvm::SmallPtrSet<const swift::ProtocolDecl *, 4> undecided;

  /// The methods that implement a requirement of an SDK protocol for their class or a subclass.
  llvm::SmallPtrSet<const Method *, 8> implementingSDK;

  /// Adds the methods and conformances that a walk of a file collected.
  void add(const MethodCollector &file) {
    llvm::DenseMap<const swift::ClassDecl *, std::vector<Method *>> methods;
    for (auto *method : file.methods) {
      add(method);
      if (const auto *owner = method->getDeclContext()->getSelfClassDecl()) {
        methods[owner].push_back(method);
      }
    }
    for (const auto *declaration : file.contexts) {
      for (auto *conformance : declaration->getLocalConformances()) {
        addConformance(*conformance);
        const auto *type = conformance->getDeclContext()->getSelfClassDecl();
        for (type = type ? type->getSuperclassDecl() : nullptr; type;
             type = type->getSuperclassDecl()) {
          for (auto *method : methods.lookup(type)) {
            addInherited(*method, *conformance);
          }
        }
      }
    }
  }

  /// Adds the conformances of another file to the undecided protocols.
  void addUndecided(const MethodCollector &file) {
    const auto protocols = undecided;
    for (const auto *protocol : protocols) {
      llvm::SmallVector<Method *, 4> required;
      for (auto *requirement : protocol->getProtocolRequirements()) {
        append(requirement, required);
      }
      for (auto *requirement : required) {
        add(requirement);
      }
    }
    for (const auto *declaration : file.contexts) {
      for (auto *conformance : declaration->getLocalConformances()) {
        if (protocols.contains(conformance->getProtocol())) {
          for (auto *method : addConformance(*conformance)) {
            add(method);
          }
        }
      }
    }
  }

private:
  /// The compiler instance's AST context.
  const swift::ASTContext &context;

  /// Adds a method with the methods that it overrides and the requirements that it can implement.
  void add(Method *method) {
    groups.insert(method);
    for (auto *overridden : method->getOverriddenDecls()) {
      connect(method, llvm::cast<Method>(overridden), method->getLoc());
    }
    // Swift links only an implementation in the class that declares the conformance. A caller also
    // finds a method that a subclass adds for an optional requirement.
    auto *owner = method->getDeclContext()->getSelfClassDecl();
    if (!owner) {
      return;
    }
    const swift::Type self = owner->getDeclaredInterfaceType();
    for (auto *conformance : owner->getAllConformances()) {
      for (auto *requirement : requirements(conformance->getProtocol(), *method)) {
        if (haveFittingTypes(method, requirement, self)) {
          connect(method, requirement, method->getLoc());
          if (isSDKRequirement(requirement)) {
            implementingSDK.insert(method);
          } else if (isInProgram(method) && !isOutsideSDK(owner)) {
            undecided.insert(conformance->getProtocol());
          }
        }
      }
    }
  }

  /// Connects a method with the requirements that it implements for a subclass of its class.
  ///
  /// Swift does not link the two if their Swift names differ. A caller finds the method all the
  /// same, because it has the selector.
  void addInherited(Method &method, const swift::ProtocolConformance &conformance) {
    const swift::Type self = conformance.getDeclContext()->getDeclaredInterfaceType();
    for (auto *requirement : requirements(conformance.getProtocol(), method)) {
      if (haveFittingTypes(&method, requirement, self)) {
        connect(&method, requirement, method.getLoc());
        if (isSDKRequirement(requirement)) {
          implementingSDK.insert(&method);
        }
      }
    }
  }

  /// Connects the requirements of an Objective-C protocol with their implementations.
  ///
  /// \returns The implementations.
  llvm::SmallVector<Method *, 4> addConformance(const swift::ProtocolConformance &conformance) {
    llvm::SmallVector<Method *, 4> all;
    if (!conformance.getProtocol()->isObjC()) {
      return all;
    }
    for (auto *requirement : conformance.getProtocol()->getProtocolRequirements()) {
      auto *witness = conformance.getWitnessDecl(requirement);
      llvm::SmallVector<Method *, 2> required;
      llvm::SmallVector<Method *, 2> implementing;
      append(requirement, required);
      // The importer records an optional property without an implementation as its own witness.
      if (!witness || witness == requirement) {
        if (!required.empty() && requirement->getAttrs().hasAttribute<swift::OptionalAttr>() &&
            isOutsideSDK(requirement) &&
            hasImportedAncestor(conformance.getDeclContext()->getSelfClassDecl())) {
          groups.insert(required.front());
          missing.push_back({required.front(), conformance.getRootNormalConformance()});
          undecided.insert(conformance.getProtocol());
        }
        continue;
      }
      append(witness, implementing);
      if (isOutsideSDK(requirement) && isInProgram(witness) &&
          !isOutsideSDK(conformance.getDeclContext()->getSelfClassDecl())) {
        undecided.insert(conformance.getProtocol());
      }
      for (auto [one, other] : llvm::zip(required, implementing)) {
        connect(one, other, conformance.getRootConformance()->getLoc());
        if (isSDKRequirement(one)) {
          implementingSDK.insert(other);
        }
        all.push_back(other);
      }
    }
    return all;
  }

  /// Puts two methods into one group.
  void connect(Method *first, Method *second, swift::SourceLoc location) {
    groups.unionSets(first, second);
    connections.emplace_back(first, location);
  }

  /// Returns the requirements of a protocol with a method's selector and kind.
  ///
  /// Clang answers for an imported protocol whether it has the selector. The answer avoids the
  /// import of the many requirements that no method of the program implements.
  llvm::SmallVector<Method *, 2> requirements(const swift::ProtocolDecl *protocol,
                                              const Method &method) const {
    llvm::SmallVector<Method *, 2> all;
    if (!protocol->isObjC()) {
      return all;
    }
    const swift::ObjCSelector selector = method.getObjCSelector();
    const auto *imported =
        llvm::dyn_cast_or_null<clang::ObjCProtocolDecl>(protocol->getClangDecl());
    if (imported && imported->getDefinition()) {
      auto &clangContext = context.getClangModuleLoader()->getClangASTContext();
      llvm::SmallVector<const clang::IdentifierInfo *, 4> pieces;
      for (const swift::Identifier piece : selector.getSelectorPieces()) {
        pieces.push_back(piece.empty() ? nullptr : &clangContext.Idents.get(piece.str()));
      }
      if (!imported->getDefinition()->getMethod(
              clangContext.Selectors.getSelector(selector.getNumArgs(), pieces.data()),
              method.isObjCInstanceMethod(), /*AllowHidden=*/true)) {
        return all;
      }
    }
    for (auto *requirement : protocol->getProtocolRequirements()) {
      append(requirement, all);
    }
    llvm::erase_if(all, [&](const Method *requirement) {
      return requirement->getObjCSelector() != selector ||
             requirement->isObjCInstanceMethod() != method.isObjCInstanceMethod();
    });
    return all;
  }
};

/// Whether key-value observing finds a method by the name of a property.
bool describesKey(const Method &method) {
  const auto *function = llvm::dyn_cast<swift::FuncDecl>(&method);
  if (!function || llvm::isa<swift::AccessorDecl>(function) || !function->isStatic() ||
      function->getParameters()->size() != 0) {
    return false;
  }
  const llvm::StringRef name = function->getObjCSelector().getSelectorPieces().front().str();
  const swift::ASTContext &context = function->getASTContext();
  const swift::Type result = function->getResultInterfaceType();
  if (name.starts_with("automaticallyNotifiesObserversOf")) {
    return result->getAnyNominal() == context.getBoolDecl();
  }
  const auto *set = result->getAs<swift::BoundGenericStructType>();
  return name.starts_with("keyPathsForValuesAffecting") && set &&
         set->getDecl() == context.getSetDecl() &&
         set->getGenericArgs().front()->getAnyNominal() == context.getStringDecl();
}

/// Chooses the selectors of the program's methods and collects the errors.
class Renaming {
public:
  /// Creates a renaming for the program of a compiler instance.
  Renaming(swift::CompilerInstance &instance, llvm::StringRef prefix)
      : instance(instance), context(instance.getASTContext()), prefix(prefix) {}

  /// Emits the collected errors.
  void emitErrors() const {
    for (const auto &[location, message] : errors) {
      context.Diags.diagnose(location, swift::diag::bridged_error, message);
    }
  }

  /// Reports a method that the source must not declare.
  void checkSource(const Method &method) {
    const auto *accessor = llvm::dyn_cast<swift::AccessorDecl>(&method);
    const auto *type = method.getDeclContext()->getSelfClassDecl();
    if (!declarationOf(method)->getAttrs().hasAttribute<swift::NSManagedAttr>()) {
      return;
    }
    if (!accessor) {
      report(method.getLoc(), "'@NSManaged' is supported only for properties; the runtime cannot "
                              "check the types of a method without a body");
    } else if (accessor->isGetter() && type && !isOutsideSDK(type)) {
      report(accessor->getStorage()->getLoc(),
             "'@NSManaged' is not supported in an extension of '" + type->getNameStr().str() +
                 "'; a hidden subclass can have a property with the same name and another type");
    }
  }

  /// Returns the selector of a group.
  ///
  /// \param members The methods of the group.
  /// \param location The place that connects the group, for an error if its methods already have
  /// two selectors.
  /// \returns The new selector, or std::nullopt if the methods keep their selectors.
  std::optional<swift::ObjCSelector> selector(llvm::ArrayRef<Method *> members,
                                              swift::SourceLoc location) {
    std::optional<swift::ObjCSelector> assigned;
    bool hasConflict = false;
    for (const auto *member : members) {
      const swift::ObjCSelector name = member->getObjCSelector();
      if (!isInProgram(member) && hasPrefix(name) && !hasMark(name)) {
        hasConflict |= assigned && *assigned != name;
        assigned = name;
      }
    }
    const bool keepsName =
        llvm::any_of(members, [&](const Method *member) { return keepsSelector(*member); });
    // Swift gives an override the selector of the method in the other module.
    for (const auto *member : members) {
      const swift::ObjCSelector name = member->getObjCSelector();
      if (isInProgram(member) && hasPrefix(name) &&
          llvm::none_of(members, [&](const Method *other) {
            return !isInProgram(other) && other->getObjCSelector() == name;
          })) {
        report(declarationOf(*member)->getLoc(),
               "Objective-C names that start with '" + prefix.str() +
                   "' are reserved; give the declaration another name");
        return std::nullopt;
      }
    }
    if (hasConflict || (assigned && keepsName)) {
      report(location, "another module of the program already gave '" +
                           assigned->getSelectorPieces().front().str().str() +
                           "' its Objective-C name; declare the conformance or the override in the "
                           "module of the class");
      return std::nullopt;
    }
    if (keepsName) {
      return std::nullopt;
    }
    if (assigned) {
      return assigned;
    }
    // The smallest name does not depend on the order in which the compiler found the methods.
    std::string name;
    for (const auto *member : members) {
      std::string candidate = hashOf(*member);
      if (name.empty() || candidate < name) {
        name = std::move(candidate);
      }
    }
    return extended(members.front()->getObjCSelector(), name + "_");
  }

  /// Returns the marked selector of a method that keeps its selector only because of its group.
  ///
  /// The class of the method is below an imported class, and that class can have a hidden method
  /// with the selector. Only the runtime knows that method, so the embedding application decides.
  /// It cannot decide for an extension of an imported class, because hidden subclasses can load
  /// later. The function reports an error for such a method.
  ///
  /// \param groups The groups, one of which keeps its selector and has the method.
  /// \returns The selector, or std::nullopt if the method needs no mark.
  std::optional<swift::ObjCSelector> markedSelector(const Method &method,
                                                    const SelectorGroups &groups) {
    const auto *type = method.getDeclContext()->getSelfClassDecl();
    if (keepsSelector(method) || hasMark(method.getObjCSelector()) || !hasImportedAncestor(type)) {
      return std::nullopt;
    }
    // The SDK declares the types if the method overrides an imported one or implements a
    // requirement of an SDK protocol, also through a method that it overrides.
    for (const Method *one = &method; one; one = one->getOverriddenDecl()) {
      if (groups.implementingSDK.contains(one) ||
          (!isInProgram(one) && !hasMark(one->getObjCSelector()))) {
        return std::nullopt;
      }
    }
    if (!isOutsideSDK(type)) {
      std::string message;
      llvm::raw_string_ostream stream(message);
      stream << '\'' << declarationOf(method)->getName()
             << "' has to keep its Objective-C name because a system class implements the same "
                "requirement; a hidden subclass of '"
             << type->getName()
             << "' can have a method with that name and other types; give the requirement another "
                "name";
      stream.flush();
      report(declarationOf(method)->getLoc(), message);
      return std::nullopt;
    }
    return extended(method.getObjCSelector(), mark);
  }

  /// Reports a missing method if its requirement keeps its selector.
  ///
  /// The runtime then looks for that selector in the class, and an imported class can have a hidden
  /// method with it. A requirement that an SDK protocol declares too is no error, because the SDK
  /// defines the types of such a method.
  ///
  /// \param members The group of the requirement.
  void check(const MissingMethod &missing, llvm::ArrayRef<Method *> members) {
    if (llvm::none_of(members, [&](const Method *member) { return keepsSelector(*member); }) ||
        llvm::any_of(members, isSDKRequirement)) {
      return;
    }
    const auto *type = missing.conformance->getDeclContext()->getSelfClassDecl();
    std::string message;
    llvm::raw_string_ostream stream(message);
    stream << "the optional '" << declarationOf(*missing.requirement)->getName() << "' of '"
           << missing.conformance->getProtocol()->getName()
           << "' has to keep its Objective-C name, and '" << type->getName()
           << "' does not implement it; a call could run a hidden method of '" << type->getName()
           << "' with other types; give the requirement another name";
    stream.flush();
    report(missing.conformance->getLoc(), message);
  }

private:
  /// The text between the prefix and the old selector of a marked method.
  static constexpr llvm::StringLiteral mark = "kept_";
  /// The compiler instance of the program.
  swift::CompilerInstance &instance;
  /// The compiler instance's AST context.
  swift::ASTContext &context;
  /// The start of the new selectors.
  llvm::StringRef prefix;
  /// The places and texts of the errors.
  std::vector<std::pair<swift::SourceLoc, std::string>> errors;

  /// Returns the property or the subscript of an accessor, or the method itself.
  static const swift::ValueDecl *declarationOf(const Method &method) {
    if (const auto *accessor = llvm::dyn_cast<swift::AccessorDecl>(&method)) {
      return accessor->getStorage();
    }
    return &method;
  }

  /// Whether a method and the methods of its group keep their selector.
  bool keepsSelector(const Method &method) const {
    return isInProgram(&method)
               ? declarationOf(method)->getAttrs().hasAttribute<swift::NSManagedAttr>() ||
                     describesKey(method)
               : !hasPrefix(method.getObjCSelector()) || hasMark(method.getObjCSelector());
  }

  /// Whether a selector belongs to a marked method.
  bool hasMark(swift::ObjCSelector selector) const {
    llvm::StringRef name = selector.getSelectorPieces().front().str();
    return name.consume_front(prefix) && name.starts_with(mark);
  }

  /// Returns a selector with the prefix and a text before it.
  swift::ObjCSelector extended(swift::ObjCSelector selector, llvm::StringRef text) const {
    llvm::SmallVector<swift::Identifier, 4> pieces(selector.getSelectorPieces());
    pieces.front() = context.getIdentifier((prefix + text + pieces.front().str()).str());
    return swift::ObjCSelector(context, selector.getNumArgs(), pieces);
  }

  /// Whether a selector starts with the prefix.
  bool hasPrefix(swift::ObjCSelector selector) const {
    return selector.getSelectorPieces().front().str().starts_with(prefix);
  }

  /// Returns the first 128 bits of the hash of a method's type as hexadecimal digits.
  ///
  /// The digits keep a caller away from a method with other types, also in a program that wants to
  /// read memory as the wrong type. With 64 bits, someone could search for two types with the same
  /// digits.
  static std::string hashOf(const Method &method) {
    swift::Mangle::ASTMangler mangler(method.getASTContext());
    const std::string type = mangler.mangleTypeAsUSR(comparableType(&method)->getCanonicalType());
    const auto digest = llvm::SHA256::hash(llvm::arrayRefFromStringRef(type));
    return llvm::toHex(llvm::ArrayRef(digest).take_front(16), /*LowerCase=*/true);
  }

  /// Collects an error, or nothing if a primary file exists and the place is in another file.
  ///
  /// The compiler sees every file for each primary file, and only one of them reports the error.
  void report(swift::SourceLoc location, const std::string &message) {
    const swift::SourceManager &sourceManager = instance.getSourceMgr();
    location = swift_toolchain::programPlace(sourceManager, location).location;
    const auto primaryFiles = instance.getPrimarySourceFiles();
    if (primaryFiles.empty() || location.isInvalid() ||
        llvm::any_of(primaryFiles, [&](const swift::SourceFile *file) {
          return file->getBufferID() == sourceManager.findBufferContainingLoc(location);
        })) {
      errors.emplace_back(location, message);
    }
  }
};

/// Sets the selector of a method or an accessor.
void setSelector(Method *method, swift::ObjCSelector selector) {
  if (auto *attribute = method->getAttrs().getAttribute<swift::ObjCAttr>()) {
    attribute->setName(selector, /*implicit=*/true);
  } else {
    method->getAttrs().add(
        swift::ObjCAttr::create(method->getASTContext(), selector, /*implicitName=*/true));
  }
}

/// Chooses the new selectors and collects the errors.
///
/// \returns The methods of the program that get a new selector. No selector has changed yet,
/// because a change must not affect the decision about a later group.
std::vector<std::pair<Method *, swift::ObjCSelector>> chooseSelectors(const SelectorGroups &groups,
                                                                      Renaming &renaming) {
  llvm::DenseMap<Method *, swift::SourceLoc> locations;
  for (const auto &[method, location] : groups.connections) {
    locations.try_emplace(groups.groups.getLeaderValue(method), location);
  }
  const auto membersOf = [&](Method *method) {
    return llvm::to_vector<4>(groups.groups.members(method));
  };
  std::vector<std::pair<Method *, swift::ObjCSelector>> changes;
  for (const auto &group : groups.groups) {
    if (!group->isLeader()) {
      continue;
    }
    const llvm::SmallVector<Method *, 4> members = membersOf(group->getData());
    const auto shared = renaming.selector(members, locations.lookup(group->getData()));
    for (auto *member : members) {
      if (!isInProgram(member)) {
        continue;
      }
      if (const auto selector = shared ? shared : renaming.markedSelector(*member, groups)) {
        changes.emplace_back(member, *selector);
      }
    }
  }
  for (const MissingMethod &missing : groups.missing) {
    renaming.check(missing, membersOf(missing.requirement));
  }
  return changes;
}

} // namespace

void swift_toolchain::renameObjectiveCMethods(swift::CompilerInstance &instance,
                                              llvm::StringRef prefix) {
  swift::ASTContext &context = instance.getASTContext();
  if (context.hadError()) {
    return;
  }
  MethodCollector program(/*onlyTypes=*/false);
  for (auto *unit : instance.getMainModule()->getFiles()) {
    if (auto *file = llvm::dyn_cast<swift::SourceFile>(unit)) {
      file->walk(program);
    }
  }
  if (program.contexts.empty()) {
    return;
  }
  Renaming renaming(instance, prefix);
  for (const auto *method : program.methods) {
    renaming.checkSource(*method);
  }
  SelectorGroups groups(context);
  groups.add(program);
  for (const auto &[method, selector] : chooseSelectors(groups, renaming)) {
    setSelector(method, selector);
  }
  renaming.emitErrors();
}

void swift_toolchain::checkObjectiveCNames(swift::CompilerInstance &instance,
                                           llvm::StringRef prefix) {
  swift::ASTContext &context = instance.getASTContext();
  if (context.hadError()) {
    return;
  }
  Renaming renaming(instance, prefix);
  // The type checker reads declarations of other files on demand. Their errors belong to these
  // files, and an open transaction also keeps them out of the state of the diagnostic engine.
  swift::DiagnosticTransaction otherFiles(context.Diags);
  const auto primaryFiles = instance.getPrimarySourceFiles();
  SelectorGroups groups(context);
  MethodCollector primary(/*onlyTypes=*/false);
  for (auto *file : primaryFiles) {
    file->walk(primary);
  }
  for (const auto *method : primary.methods) {
    renaming.checkSource(*method);
  }
  groups.add(primary);
  // A class of another file can decide whether a requirement keeps its selector.
  if (!groups.undecided.empty()) {
    MethodCollector others(/*onlyTypes=*/true);
    for (auto *unit : instance.getMainModule()->getFiles()) {
      auto *file = llvm::dyn_cast<swift::SourceFile>(unit);
      if (file && !llvm::is_contained(primaryFiles, file)) {
        file->walk(others);
      }
    }
    groups.addUndecided(others);
  }
  chooseSelectors(groups, renaming);
  otherFiles.abort();
  renaming.emitErrors();
}
