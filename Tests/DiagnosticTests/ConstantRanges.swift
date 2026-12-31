// The check compiles this file with the module of `ConstantRangesModule.swift`. A comment with `^`
// marks the column of a warning in the code above it. The word `bound` stands for a bound that can
// change, and `range` for an argument that is no range of integers. The compiler must report these
// warnings and nothing else in this file. If a macro copies a range, the compiler warns about the
// copy too, and the check ignores that warning.
//
// The compiler of Xcode 27.2 reports the same warnings at the same places.
//
// Parentheses and spaces are part of the test, so the formatter must not change them.
// swiftformat:disable all
// swiftlint:disable colon force_try force_unwrapping

import Loops

/// The value whose members and calls are bounds that can change. No program runs this file, so
/// their results do not matter.
struct Box {
    /// The elements for a bound with two members, `box.items.count`.
    var items = [1, 2, 3]

    /// The optional number for the left side of `??`. The compiler reports it as no integer range.
    var maybe: Int?

    /// The method for a bound that the compiler reports at the name of the method.
    func total() -> Int { 3 }

    /// The call for a bound that the compiler reports at the parenthesis, because `box()` names no
    /// method.
    func callAsFunction() -> Int { 3 }
}

/// The outer type of a bound with a long path. The compiler reports the last name of the path.
enum Limit {
    /// The middle of the path.
    enum Inner {
        /// The last name of the path.
        static func of(_ number: Int) -> Int { number }
    }
}

/// The member for a bound that the source writes without its type.
extension Int {
    /// The bound `.top`. Its value is constant, but the compiler reports the member.
    static var top: Int { 3 }
}

/// The function for the simplest call. The compiler does not look at its constant result.
func number() -> Int { 3 }

/// The function whose result type comes only from the range. The compiler reports it as an integer.
func generic<Value: ExpressibleByIntegerLiteral>() -> Value { 3 }

/// The function for the bound `work()()`, whose outer call names no function.
func work() -> () -> Int { { 3 } }

/// The function that needs `try` in a bound. It never fails.
func load() throws -> Int { 3 }

/// The function that needs `await` in a bound. It never suspends.
func loadLater() async -> Int { 3 }

/// The function that needs `try` for a whole range. It never fails.
func loadRange() throws -> Range<Int> { 0..<3 }

/// The function that stands for the closure of a loop. This argument can change without a warning.
func row(_ index: Int) -> Group { Group() }

/// The constant whose name still counts as a bound that can change.
let constant = 3

// MARK: Bounds

/// Joins literals. The whole range is then constant.
@PartBuilder func literals(_ n: Int) -> Group {
    Loop(0..<3) { Label("\($0)") }
    Loop(-3 ..< -1) { Label("\($0)") }
    Loop((0x0)..<0xA) { Label("\($0)") }
    Loop(0..<1_000) { Label("\($0)") }
    Loop(((0)..<(3))) { Label("\($0)") }
    Loop(0..<2 * 3 + 1) { Label("\($0)") }
    Loop(0 ..< (2 + 1)) { Label("\($0)") }
    Loop(0..<1 << 3) { Label("\($0)") }
    Loop(0..<#line) { Label("\($0)") }
    Loop(0..<3.self) { Label("\($0)") }
}

/// Uses names and members as bounds. The compiler reports a path at its last member.
@PartBuilder func names(_ n: Int, _ m: Int, _ box: Box, _ list: [Int]) -> Group {
    let local = 4
    Loop(0..<n) { Label("\($0)") }
    //       ^ bound
    Loop(0..<constant) { Label("\($0)") }
    //       ^ bound
    Loop(0..<local) { Label("\($0)") }
    //       ^ bound
    Loop(0..<list.count) { Label("\($0)") }
    //            ^ bound
    Loop(0..<box.items.count) { Label("\($0)") }
    //                 ^ bound
    Loop(0..<list[0]) { Label("\($0)") }
    //           ^ bound
    Loop(0..<n.self) { Label("\($0)") }
    //       ^ bound
    Loop((0..<n).self) { Label("\($0)") }
    //        ^ bound
    Loop(0..<(.top)) { Label("\($0)") }
    //         ^ bound
    Loop(0..<(1, 3).1) { Label("\($0)") }
    //              ^ bound
    Loop(0..<MemoryLayout<Int>.size) { Label("\($0)") }
    //                         ^ bound
    Loop(0..<[1, 2].count) { Label("\($0)") }
    //              ^ bound
}

/// Uses several bounds that can change. The compiler reports only the last one.
@PartBuilder func order(_ n: Int, _ m: Int, _ maybe: Int?) -> Group {
    Loop(n..<9) { Label("\($0)") }
    //   ^ bound
    Loop(m..<n) { Label("\($0)") }
    //       ^ bound
    Loop(n..<n + 2) { Label("\($0)") }
    //       ^ bound
    Loop(n - 1..<3) { Label("\($0)") }
    //   ^ bound
    Loop(0..<1 + n) { Label("\($0)") }
    //           ^ bound
    Loop(0..<n * 2 + 1) { Label("\($0)") }
    //       ^ bound
    Loop((maybe ?? 1)..<n) { Label("\($0)") }
    //                  ^ bound
}

/// Uses expressions that the compiler reports as a whole, even if they contain only literals.
@PartBuilder func operators(_ n: Int, _ flag: Bool, _ maybe: Int?) -> Group {
    Loop(0..<(flag ? 2 : 3)) { Label("\($0)") }
    //             ^ bound
    Loop(0..<(3 as Int)) { Label("\($0)") }
    //          ^ bound
    Loop(0 ..< -n) { Label("\($0)") }
    //         ^ bound
    Loop(0..<(+3)) { Label("\($0)") }
    //        ^ bound
    Loop(0..<(-(-3))) { Label("\($0)") }
    //        ^ bound
    Loop(0..<maybe!) { Label("\($0)") }
    //            ^ bound
    Loop(0..<Int("3")!) { Label("\($0)") }
    //               ^ bound
}

/// Uses calls as bounds. The compiler reports each of them, even with a literal as the argument.
@PartBuilder func calls(_ n: Int, _ box: Box) -> Group {
    Loop(0..<number()) { Label("\($0)") }
    //       ^ bound
    Loop(0..<box.total()) { Label("\($0)") }
    //           ^ bound
    Loop(0..<box()) { Label("\($0)") }
    //          ^ bound
    Loop(0..<generic()) { Label("\($0)") }
    //       ^ bound
    Loop(0..<work()()) { Label("\($0)") }
    //       ^ bound
    Loop(0..<{ 3 }()) { Label("\($0)") }
    //       ^ bound
    Loop(0..<max(n, 2)) { Label("\($0)") }
    //       ^ bound
    Loop(0..<Limit.Inner.of(n)) { Label("\($0)") }
    //                   ^ bound
    Loop(0..<Int(3)) { Label("\($0)") }
    //       ^ bound
    Loop(0..<Int.init(3)) { Label("\($0)") }
    //           ^ bound
    Loop(0..<Int.random(in: 1...3)) { Label("\($0)") }
    //           ^ bound
}

/// Names the module of a function or of a type. The place depends on the form of the name.
@PartBuilder func modules(_ n: Int) -> Group {
    Loop(0..<Swift.max(1, n)) { Label("\($0)") }
    //       ^ bound
    Loop(0..<Swift.Int(3)) { Label("\($0)") }
    //       ^ bound
    Loop(0..<Swift.Int(n)) { Label("\($0)") }
    //             ^ bound
    Loop(0..<Swift::max(1, n)) { Label("\($0)") }
    //              ^ bound
    Loop(0..<(Swift::max)(1, n)) { Label("\($0)") }
    //               ^ bound
    Loop(0..<Swift::Int(3)) { Label("\($0)") }
    //       ^ bound
    Loop(0..<Swift::Int(n)) { Label("\($0)") }
    //              ^ bound
    Loop(0..<Swift::Int.random(in: 1...n)) { Label("\($0)") }
    //                  ^ bound
}

/// Uses `try` and `await` in bounds. The compiler reports the expression after the keyword.
func effects() async throws {
    _ = Loop(0..<(try! load()), content: row)
    //                 ^ bound
    _ = try Loop(0..<(load() + 1), content: row)
    //                ^ bound
    _ = Loop(0..<(try load() + 1), content: row)
    //                       ^ bound
    _ = Loop(0..<(await loadLater()), content: row)
    //                  ^ bound
}

/// Uses `??`. The compiler reads the value of `.some` and nothing on the right side.
@PartBuilder func optionals(_ n: Int, _ box: Box, _ maybe: Int?) -> Group {
    Loop(0..<(nil ?? n)) { Label("\($0)") }
    Loop(0 ..< (.some(3) ?? 2)) { Label("\($0)") }
    Loop(0 ..< ((.some(-3)) ?? 2)) { Label("\($0)") }
    Loop(0 ..< (Optional.none ?? n)) { Label("\($0)") }
    Loop(0 ..< (Int?.none ?? 3)) { Label("\($0)") }
    Loop(0 ..< (Optional<Int>.none ?? 3)) { Label("\($0)") }
    Loop(0 ..< (.some(n) ?? 2)) { Label("\($0)") }
    //                ^ bound
    Loop(0 ..< (.some(n + 1) ?? 2)) { Label("\($0)") }
    //                ^ bound
    Loop(0 ..< (Optional<Int>.some(n + 1) ?? 2)) { Label("\($0)") }
    //                             ^ bound
    Loop(0 ..< (Swift.Optional.some(n) ?? 2)) { Label("\($0)") }
    //                              ^ bound
    Loop(0 ..< (Optional.some(3)!)) { Label("\($0)") }
    //                          ^ bound
    Loop(0 ..< (Optional(3) ?? 2)) { Label("\($0)") }
    //          ^ range
    Loop(0 ..< (maybe ?? 3)) { Label("\($0)") }
    //          ^ range
    Loop(0 ..< 1 + (box.maybe ?? n)) { Label("\($0)") }
    //                  ^ range
}

// MARK: Ranges

/// Passes ranges without a range operator, which can change as a whole.
@PartBuilder func ranges(
    _ n: Int, _ range: Range<Int>, _ flag: Bool, _ list: [Int], _ optional: Range<Int>?,
) -> Group {
    Loop(range) { Label("\($0)") }
    //   ^ range
    Loop((range)) { Label("\($0)") }
    //    ^ range
    Loop(range.self) { Label("\($0)") }
    //   ^ range
    Loop(list.indices) { Label("\($0)") }
    //        ^ range
    Loop(flag ? 0..<3 : 0..<5) { Label("\($0)") }
    //        ^ range
    Loop([0..<3][0]) { Label("\($0)") }
    //          ^ range
    Loop(0..<3 as Range<Int>) { Label("\($0)") }
    //         ^ range
    Loop((0..<3).clamped(to: 0..<2)) { Label("\($0)") }
    //           ^ range
    Loop(optional ?? 0..<3) { Label("\($0)") }
    //   ^ range
    Loop(.some(range) ?? 0..<3) { Label("\($0)") }
    //         ^ range
    Loop(Range(0...3)) { Label("\($0)") }
    //   ^ range
    Loop(Range<Int>(0...n)) { Label("\($0)") }
    //            ^ range
    Loop(Swift.Range<Int>(0...n)) { Label("\($0)") }
    //                  ^ range
    Loop(Swift::Range<Int>(0...n)) { Label("\($0)") }
    //                   ^ range
    Loop(Range<Int>.init(0...n)) { Label("\($0)") }
    //              ^ range
    Loop(Range(uncheckedBounds: (0, n))) { Label("\($0)") }
    //   ^ range
    Loop(Swift::Range(uncheckedBounds: (0, n))) { Label("\($0)") }
    //          ^ range
}

/// Passes a whole range after `try`. The compiler does not look for constant bounds in it.
func effectRanges() throws {
    _ = Loop(try! loadRange(), content: row)
    //            ^ range
    _ = Loop(try! 0..<load(), content: row)
    //             ^ range
}

// MARK: Calls

/// Spells the call of a marked initializer in the ways that the compiler checks.
@PartBuilder func spellings(_ n: Int) -> Group {
    Loops.Loop(0..<n) { Label("\($0)") }
    //             ^ bound
    Loops::Loop(0..<n) { Label("\($0)") }
    //              ^ bound
    Loop.init(0..<n) { Label("\($0)") }
    //            ^ bound
    Loop<Range<Int>, Int>(0..<n) { Label("\($0)") }
    //                        ^ bound
    (Loop)(0..<n) { Label("\($0)") }
    //         ^ bound
    (Loop).init(0..<n) { Label("\($0)") }
    //              ^ bound
    (Loops.Loop)(0..<n) { Label("\($0)") }
    //               ^ bound
    Loop.self(0..<n) { Label("\($0)") }
    //            ^ bound
    Loop.self.init(0..<n) { Label("\($0)") }
    //                 ^ bound
    Loop(
        0
            ..< n
        //      ^ bound
    ) { index in
        Loop(0..<index) { Label("\($0)") }
        //       ^ bound
    }
}

/// Uses a marked initializer as a value. The compiler does not check a call of the value.
func values(_ n: Int) {
    let make: (Range<Int>, (Int) -> Group) -> Loop<Range<Int>, Int> = Loop.init(_:content:)
    _ = make(0..<n, row)
    _ = (Loop.init)(0..<n, content: row)
    _ = (Loop.init(_:content:))(0..<n, row)
    _ = Loop.init.self(0..<n, content: row)
    _ = Loop.init(_:content:).self(0..<n, row)
}

/// Uses the initializers of other parts, and one without the attribute.
@PartBuilder func parts(_ n: Int, _ one: Int?, _ several: Set<Int>) -> Group {
    Loop(0..<n, id: \.self) { Label("\($0)") }
    Table(0..<n) { Label("\($0)") }
    //        ^ bound
    Table(0..<n, selection: one) { Label("\($0)") }
    //        ^ bound
    Table(0..<n, selection: several) { Label("\($0)") }
    //        ^ bound
    Group {
        Loop(0..<n) { Label("\($0)") }
        //       ^ bound
        Loop(0..<3) { Label("\($0)") }
    }
}

infix operator **: MultiplicationPrecedence
infix operator <->: RangeFormationPrecedence

/// The operator that joins two bounds, as `*` does.
func ** (left: Int, right: Int) -> Int { left * right }

/// The operator that forms a range, as `..<` does.
func <-> (left: Int, right: Int) -> Range<Int> { left..<right }

/// Uses operators of the program. They follow the rule for those of Swift.
@PartBuilder func ownOperators(_ n: Int) -> Group {
    Loop(0..<2 ** 3) { Label("\($0)") }
    Loop(0..<n ** 2) { Label("\($0)") }
    //       ^ bound
    Loop(0 <-> 3) { Label("\($0)") }
}

/// Uses ranges in clauses of `#if`. The compiler checks only the clause that it compiles.
@PartBuilder func clauses(_ n: Int) -> Group {
    #if os(watchOS)
        Loop(0..<n) { Label("\($0)") }
    #else
        Loop(0..<n) { Label("\($0)") }
        //       ^ bound
    #endif
    Loop(0 ..< 3
        #if os(watchOS)
            .advanced(by: n)
        #endif
    ) { Label("\($0)") }
    Loop(0 ..< 3
        #if os(iOS)
            .advanced(by: n)
        //   ^ bound
        #endif
    ) { Label("\($0)") }
}

// MARK: Declarations

/// Copies a stored property into a peer, as `@Observable` does for the properties of a class.
@attached(peer, names: prefixed(_))
macro ObservationTracked() =
    #externalMacro(module: "ObservationMacros", type: "ObservationTrackedMacro")

/// Marks the copies that `ObservationTracked` makes.
@attached(accessor, names: named(willSet))
macro ObservationIgnored() =
    #externalMacro(module: "ObservationMacros", type: "ObservationIgnoredMacro")

/// The class with initial values that a macro copies.
final class Page {
    /// The constant that the initial value below names.
    static let count = 3

    /// The loop over literals.
    @ObservationTracked
    var fixed = Loop(0..<3, content: row)

    /// The loop to a constant.
    @ObservationTracked
    var changing = Loop(0..<Page.count, content: row)
    //                           ^ bound
}

/// The function that is deprecated itself. The warning about a range is no deprecation and stays.
@available(*, deprecated)
@PartBuilder func deprecated(_ n: Int) -> Group {
    Loop(0..<n) { Label("\($0)") }
    //       ^ bound
}

/// The function that no program can call. The compiler still checks its body.
@available(*, unavailable)
@PartBuilder func unavailable(_ n: Int) -> Group {
    Loop(0..<n) { Label("\($0)") }
    //       ^ bound
}

/// The function with a deprecated use that the program ignores. The attribute has no effect on a
/// range.
@diagnose(DeprecatedDeclaration, as: ignored)
func ignored(_ n: Int) {
    _ = deprecated(n)
    _ = Loop(0..<n, content: row)
    //           ^ bound
}

/// The function in which a deprecated use is an error. The warning about a range stays a warning.
@diagnose(DeprecatedDeclaration, as: error)
func strict(_ n: Int) {
    _ = Loop(0..<n, content: row)
    //           ^ bound
}

// MARK: Marked functions of a program

/// The function with a range that must not change and other parameters without this rule.
@_semantics("swiftui.requires_constant_range")
func marked(_ size: Int, _ range: Range<Int>, _ action: (Int) -> Group) {}

/// The function with two ranges. The compiler can give a warning for each of them.
@_semantics("swiftui.requires_constant_range")
func pair(_ first: Range<Int>, _ second: ClosedRange<Int>) {}

/// The function with ranges of other types. The attribute applies to each type of bound.
@_semantics("swiftui.requires_constant_range")
func others<Bound: Comparable>(_ first: Range<UInt8>, _ second: Range<Bound>) {}

/// The function without a range that must be constant. An optional range, a closure, and a variadic
/// parameter have other types.
@_semantics("swiftui.requires_constant_range")
func unchecked(
    _ size: Int, _ one: Range<Int>?, _ later: @autoclosure () -> Range<Int>, _ all: Range<Int>...,
) {}

/// The function with a default value. The compiler checks only the arguments of the call.
@_semantics("swiftui.requires_constant_range")
func standard(size: Int = constant, range: Range<Int> = 0..<constant) {}

/// The function that the compiler can evaluate. Its result is constant.
@_semantics("constant_evaluable")
func evaluated() -> Int { 3 }

/// Calls the marked functions above with constant and with other arguments.
func callMarked(_ n: Int, _ range: Range<Int>, _ closed: ClosedRange<Int>) {
    marked(n, 0..<3, row)
    marked(n, 0..<n, row)
    //            ^ bound
    marked(n, range, row)
    //        ^ range
    marked(n, 0..<evaluated(), row)
    pair(0..<3, 0...3)
    pair(0..<n, 0...n)
    //       ^ bound
    //              ^ bound
    pair(0..<3, closed)
    //          ^ range
    others(0..<3, 0..<3)
    others(0..<UInt8(n), 0..<n)
    //         ^ bound
    //                       ^ bound
    others(0..<3, 0..<Double(n))
    //                ^ range
    unchecked(n, 0..<n, 0..<n, 0..<n)
    standard()
    standard(size: n)
    standard(size: n, range: 0..<n)
    //                           ^ bound
}

/// Passes its own range to another marked function. The callers of this function follow the rule.
@_semantics("swiftui.requires_constant_range")
func forward(_ range: Range<Int>, _ n: Int) {
    marked(n, range, row)
    marked(n, 0..<range.count, row)
    //                  ^ bound
    marked(n, 0..<n, row)
    //            ^ bound
    let later = { marked(n, range, row) }
    later()
}

/// The class whose marked initializer and method a subclass uses.
class Printer {
    /// The initializer that `super.init` calls.
    @_semantics("swiftui.requires_constant_range")
    init(_ range: Range<Int>) {}

    /// The method that the subclass overrides.
    @_semantics("swiftui.requires_constant_range")
    func run(_ range: Range<Int>) {}
}

/// The class whose override has no attribute.
final class QuietPrinter: Printer {
    /// Passes a range that can change to the marked initializer.
    init(_ n: Int) {
        super.init(0..<n)
        //             ^ bound
    }

    /// Passes on its range. An override does not inherit the attribute, so the compiler reports it.
    override func run(_ range: Range<Int>) {
        super.run(range)
        //        ^ range
    }
}

/// Calls the methods. If the source only names a method, no warning has a place.
func callMethods(_ n: Int, _ printer: Printer?, _ quiet: QuietPrinter) {
    printer?.run(0..<n)
    //               ^ bound
    quiet.run(0..<n)
    let run = Printer(0..<3).run
    run(0..<n)
    Printer.run(quiet)(0..<n)
}
