/// The type of the members in the first class of each pair.
@protocol Reader
@end

/// The type of the members in the second class. It does not inherit from `Reader`.
@protocol Writer
@end

/// The class that `WeakMembers.swift` compares with a protocol, a subclass, and another class.
__attribute__((objc_root_class)) @interface Item
@end

/// The subclass of the pair in which the compiler prefers one member.
@interface Book : Item
@end

/// The class that has no common superclass with `Item`.
__attribute__((objc_root_class)) @interface Shelf
@end

/// The first class of the pair whose members come from Objective-C.
__attribute__((objc_root_class)) @interface OldFirst
/// The member that Swift imports as `unowned(unsafe)`, because Objective-C declares it with `assign`.
@property(nonatomic, assign, nullable) id<Reader> source;
@end

/// The second class of the pair whose members come from Objective-C.
__attribute__((objc_root_class)) @interface OldSecond
/// The member that `read` finds beside the one of `OldFirst`.
@property(nonatomic, assign, nullable) id<Writer> source;
@end
