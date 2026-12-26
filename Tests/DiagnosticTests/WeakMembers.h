/// The role of a delegate protocol.
@protocol Reader
@end

/// The role of another delegate protocol, without a relation to the first one.
@protocol Writer
@end

/// An object that a member refers to.
__attribute__((objc_root_class)) @interface Item
@end

/// A more specific object.
@interface Book : Item
@end

/// An object without a relation to the other ones.
__attribute__((objc_root_class)) @interface Shelf
@end

/// A class with the members that Objective-C declares with `assign`.
__attribute__((objc_root_class)) @interface OldFirst
/// A member whose type is a protocol in both classes.
@property(nonatomic, assign, nullable) id<Reader> source;
@end

/// A class whose member has the same name and another type.
__attribute__((objc_root_class)) @interface OldSecond
/// A member whose type is a protocol in both classes.
@property(nonatomic, assign, nullable) id<Writer> source;
@end
