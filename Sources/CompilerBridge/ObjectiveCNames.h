#ifndef SWIFT_COMPILER_OBJECTIVE_C_NAMES_H
#define SWIFT_COMPILER_OBJECTIVE_C_NAMES_H

#include "llvm/ADT/StringRef.h"

namespace swift {
class CompilerInstance;
} // namespace swift

namespace swift_toolchain {

/// Gives the Objective-C methods of a program selectors that no imported module has.
///
/// The Objective-C runtime finds a method by its selector and does not compare types. A framework
/// can therefore call a method of the program that only shares a selector with one of its own. The
/// new selector is the prefix, 32 hexadecimal digits, an underscore, and the old selector. The
/// digits are a hash of the method's Swift type, so two methods with different types have different
/// selectors. The accessors of a property get new selectors, and the property keeps its name.
///
/// A method, the methods that it overrides, the requirements that it implements, and their other
/// implementations share one selector. They keep the old one if an imported module declares one of
/// them. The accessors of an `@NSManaged` property also keep theirs, and so do the methods that
/// key-value observing finds by the name of a property.
///
/// A method can keep its selector only because an imported method implements the same requirement
/// of the program. If its class is below an imported class, that class can have a hidden method
/// with the selector. The new selector of such a method is the prefix, `kept_`, and the old
/// selector. The embedding application gives it the old one if the imported class has no method
/// with it.
///
/// The function reports an error in these cases. If the instance has primary files, it reports only
/// the errors in these files.
///
/// - A name in the source starts with the prefix.
/// - A method is `@NSManaged`.
/// - An `@NSManaged` property is in an extension of an imported class.
/// - Methods that have to share one selector already have two.
/// - A method in an extension of an imported class would need the mark `kept_`. Hidden subclasses
///   of that class can load later, so the embedding application cannot check them.
/// - An optional requirement keeps its selector, and a class below an imported class adopts the
///   protocol without a method for it. The class can have a hidden method with that selector. A
///   requirement that an SDK protocol declares is allowed.
///
/// It does nothing if the instance already has an error.
///
/// \param instance An instance after performSema() and before SILGen. SILGen and IRGen read the
/// selectors from the declarations.
/// \param prefix The start of the new selectors, which has to be the start of an identifier.
void renameObjectiveCMethods(swift::CompilerInstance &instance, llvm::StringRef prefix);

/// Reports the errors of renameObjectiveCMethods in the primary files and changes no selector.
///
/// An editor asks for the errors of one file while the others can be incomplete. The function reads
/// another file only if a class in a primary file lacks a method for an optional requirement. It
/// then reads only the conformances to the same protocol, and it drops the errors that the type
/// checker finds there. A class in a function body of another file can therefore change what
/// renameObjectiveCMethods reports for the program.
///
/// \param instance An instance with primary files after performSema().
/// \param prefix The start of the new selectors, which has to be the start of an identifier.
void checkObjectiveCNames(swift::CompilerInstance &instance, llvm::StringRef prefix);

} // namespace swift_toolchain

#endif
