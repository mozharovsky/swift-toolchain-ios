#ifndef SWIFT_COMPILER_OBJECTIVE_C_CHECKS_H
#define SWIFT_COMPILER_OBJECTIVE_C_CHECKS_H

namespace swift {
class CompilerInstance;
} // namespace swift

namespace swift_toolchain {

/// Reports an error for each member use that Swift does not check or cannot compile.
///
/// - A use of a member through `AnyObject` or `AnyObject.Type`. The Objective-C runtime finds the
///   member by its selector, and the object can have a member with other types.
/// - A use of an optional requirement that is asynchronous. SILGen has no lowering for it and ends
///   the process.
///
/// The errors go through the instance's diagnostic engine, so the frontend stops before SILGen. The
/// function does nothing if the instance already has an error. If the instance has primary files,
/// it checks only these.
///
/// \param instance An instance after performSema().
void checkObjectiveCCalls(swift::CompilerInstance &instance);

} // namespace swift_toolchain

#endif
