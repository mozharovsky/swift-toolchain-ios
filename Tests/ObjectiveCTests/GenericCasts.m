#import "GenericCasts.h"
#import <dlfcn.h>

@implementation Shelf
@end

@implementation LabeledShelf
@end

static NSInteger castCount = 0;

NSInteger runtimeCastCount(void) {
  return castCount;
}

// The program calls the functions of this file instead of the functions of the Swift runtime with
// the same names. Each function counts the call and passes it on. An application that checks the
// casts of a program replaces the functions in the same way.

/// Counts a call and finds the function of the runtime.
static void *countCall(const char *name) {
  castCount += 1;
  return dlsym(RTLD_NEXT, name);
}

const void *swift_dynamicCastObjCClass(const void *object, const void *target) {
  const void *(*original)(const void *, const void *) = countCall(__func__);
  return original(object, target);
}

const void *swift_dynamicCastObjCClassUnconditional(const void *object, const void *target,
                                                    const char *file, unsigned line,
                                                    unsigned column) {
  const void *(*original)(const void *, const void *, const char *, unsigned, unsigned) =
      countCall(__func__);
  return original(object, target, file, line, column);
}

const void *swift_dynamicCastMetatype(const void *type, const void *target) {
  const void *(*original)(const void *, const void *) = countCall(__func__);
  return original(type, target);
}

bool swift_dynamicCast(void *destination, void *source, const void *sourceType,
                       const void *targetType, size_t flags) {
  bool (*original)(void *, void *, const void *, const void *, size_t) = countCall(__func__);
  return original(destination, source, sourceType, targetType, flags);
}
