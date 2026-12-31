// The check compiles this file as the module `Loops`, which `ConstantRanges.swift` imports. The
// attribute asks the compiler for a warning if a call passes a range that can change.
// swiftformat:disable unusedArguments

/// The part of a page that a loop or a label creates.
public protocol Part {}

/// The part with a text.
public struct Label: Part {
    /// Creates a label.
    public init(_ text: String) {}
}

/// The part that holds other parts.
public struct Group: Part {
    /// Creates a group with the parts of a closure.
    public init(@PartBuilder parts: () -> Group) {}

    /// Creates an empty group.
    public init() {}
}

/// The result builder for closures and functions with several parts.
@resultBuilder public enum PartBuilder {
    /// Joins the parts of a block.
    public static func buildBlock(_ parts: any Part...) -> Group { Group() }
}

/// The part that repeats its content for the elements of a collection.
public struct Loop<Data: RandomAccessCollection, ID: Hashable>: Part {
    /// Creates a loop whose elements have their own identity. The data can change.
    public init(
        _ data: Data, id: KeyPath<Data.Element, ID>,
        @PartBuilder content: (Data.Element) -> Group,
    ) {}
}

/// The loop over the numbers of a range.
public extension Loop where Data == Range<Int>, ID == Int {
    /// Creates a loop over a range that must not change.
    @_semantics("swiftui.requires_constant_range")
    init(_ data: Range<Int>, @PartBuilder content: (Int) -> Group) {}
}

/// The part whose rows can be selected.
public struct Table: Part {
    /// Creates a table over a range that must not change.
    @_semantics("swiftui.requires_constant_range")
    public init(_ data: Range<Int>, @PartBuilder content: (Int) -> Group) {}

    /// Creates a table with one selected row.
    @_semantics("swiftui.requires_constant_range")
    public init(_ data: Range<Int>, selection: Int?, @PartBuilder content: (Int) -> Group) {}

    /// Creates a table with several selected rows.
    @_semantics("swiftui.requires_constant_range")
    public init(_ data: Range<Int>, selection: Set<Int>, @PartBuilder content: (Int) -> Group) {}
}
