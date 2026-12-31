// The check compiles this file as the module `Loops`, which `ConstantRanges.swift` imports. The
// attribute asks the compiler for a warning if a call passes a range that can change. The check
// compiles the calls and never runs them, so the declarations only have the right types.
// swiftformat:disable unusedArguments

/// The type of every value that a closure with ranges can hold.
public protocol Part {}

/// The part that fills the closure of a loop.
public struct Label: Part {
    /// Creates a label and ignores the text. The text uses the index of the loop.
    public init(_ text: String) {}
}

/// The part for a loop inside another closure, and the result of ``PartBuilder``.
public struct Group: Part {
    /// Creates a group and never calls the closure. The compiler checks the ranges in it.
    public init(@PartBuilder parts: () -> Group) {}

    /// Creates the group that stands for any content.
    public init() {}
}

/// The result builder that lets `ConstantRanges.swift` write several loops in one body.
@resultBuilder public enum PartBuilder {
    /// Returns an empty group. The parts of the block are not kept.
    public static func buildBlock(_ parts: any Part...) -> Group { Group() }
}

/// The part whose initializers differ in the attribute. It repeats nothing.
public struct Loop<Data: RandomAccessCollection, ID: Hashable>: Part {
    /// Accepts data that can change, because this initializer has no attribute.
    public init(
        _ data: Data, id: KeyPath<Data.Element, ID>,
        @PartBuilder content: (Data.Element) -> Group,
    ) {}
}

/// The loop with the initializer that most calls of the check use.
public extension Loop where Data == Range<Int>, ID == Int {
    /// Requires a constant range and never calls the closure.
    @_semantics("swiftui.requires_constant_range")
    init(_ data: Range<Int>, @PartBuilder content: (Int) -> Group) {}
}

/// The part with a marked range beside another argument.
public struct Table: Part {
    /// Requires a constant range without another value.
    @_semantics("swiftui.requires_constant_range")
    public init(_ data: Range<Int>, @PartBuilder content: (Int) -> Group) {}

    /// Requires a constant range. The optional number can change.
    @_semantics("swiftui.requires_constant_range")
    public init(_ data: Range<Int>, selection: Int?, @PartBuilder content: (Int) -> Group) {}

    /// Requires a constant range. The set can change.
    @_semantics("swiftui.requires_constant_range")
    public init(_ data: Range<Int>, selection: Set<Int>, @PartBuilder content: (Int) -> Group) {}
}
