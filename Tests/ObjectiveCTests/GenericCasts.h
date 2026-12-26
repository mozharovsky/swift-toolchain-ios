#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// A generic class of Objective-C. An instance does not know its type argument.
@interface Shelf<Item> : NSObject
@end

/// A generic subclass that passes its type argument to its superclass.
@interface LabeledShelf<Item> : Shelf<Item>
@end

/// Returns how many casts the program has left to the Swift runtime.
NSInteger runtimeCastCount(void);

NS_ASSUME_NONNULL_END
