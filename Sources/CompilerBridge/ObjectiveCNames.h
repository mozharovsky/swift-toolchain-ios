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
/// new selector is the prefix, 16 hexadecimal digits, an underscore, and the old selector. The
/// digits are a hash of the method's Swift type, so two methods with different types have different
/// selectors. The accessors of a property get new selectors, and the property keeps its name.
///
/// A method, the methods that it overrides, the requirements that it implements, and their other
/// implementations share one selector. They keep the old one if an imported module declares one of
/// them. The accessors of an `@NSManaged` property also keep theirs, and so do the methods that
/// key-value observing finds by the name of a property.
///
/// The function reports an error in three cases. If the instance has primary files, it reports only
/// the errors in these. A name in the source starts with the prefix, a
/// method is `@NSManaged`, or methods that have to share one selector already have two. It does
/// nothing if the instance already has an error.
///
/// \param instance An instance after performSema() and before SILGen. SILGen and IRGen read the
/// selectors from the declarations.
/// \param prefix The start of the new selectors, which has to be the start of an identifier.
void renameObjectiveCMethods(swift::CompilerInstance &instance, llvm::StringRef prefix);

} // namespace swift_toolchain

#endif
