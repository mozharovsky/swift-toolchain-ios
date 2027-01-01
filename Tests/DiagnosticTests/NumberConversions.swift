// The functions only need a type, so they do not use their parameters.
// swiftformat:disable unusedArguments

/// A point with one initializer for integers and one for floating-point numbers, as `CGPoint` has.
struct Point {
    /// Makes a point from integers.
    init(x: Int, y: Int) {}

    /// Makes a point from floating-point numbers.
    init(x: Double, y: Double) {}

    /// The form of `move` for integers. A call with both number types fits neither form.
    func move(_ x: Int, _ y: Int) {}

    /// The form of `move` that the error must suggest.
    func move(_ x: Double, _ y: Double) {}
}

/// A rectangle with the two forms of `CGRect`.
struct Area {
    /// Makes a rectangle from integers.
    init(x: Int, y: Int, width: Int, height: Int) {}

    /// Makes a rectangle from floating-point numbers.
    init(x: Double, y: Double, width: Double, height: Double) {}
}

/// The form of `draw` for integers. A call with both number types fits neither form.
func draw(x: Int, y: Int) {}

/// The form of `draw` that the error must suggest.
func draw(x: Double, y: Double) {}

/// The only form takes an integer first.
func resize(_ count: Int, _ scale: Double) {}

/// The other form does not accept a floating-point number either.
func label(_ count: Int, _ other: Int) {}

/// The second form of `label`.
func label(_ text: String, _ other: Int) {}

/// The form of `count` that fits where the result is used.
func count(_ first: Int, _ second: Int) -> Int {
    first
}

/// The form of `count` whose result has another type.
func count(_ first: Double, _ second: Double) -> String {
    ""
}

/// The form of `make` that fits where the result is used.
func make(_ first: Int, _ second: Int) -> Int {
    first
}

/// The generic form of `make`, which the error must not suggest.
func make<Item: AnyObject>(_ first: Double, _ second: Double) -> Item? {
    nil
}

// The marks have to stand on the lines of their expressions.
// swiftformat:disable wrap
// swiftlint:disable line_length

/// Mixes integers and floating-point numbers. The error must name the integer.
func mix(i: Int, j: Int, width: Double, height: Double, point: Point) {
    _ = Point(x: i, y: height) // error: cannot convert value of type 'Int' to expected argument type 'Double'
    _ = Point(x: width, y: i) // error: cannot convert value of type 'Int' to expected argument type 'Double'
    _ = Point(x: i * 20, y: height / 2) // error: cannot convert value of type 'Int' to expected argument type 'Double'
    _ = Point(x: -i, y: (width - height) / 2) // error: cannot convert value of type 'Int' to expected argument type 'Double'
    _ = Area(x: i, y: 0, width: width, height: 10) // error: cannot convert value of type 'Int' to expected argument type 'Double'
    _ = Area(x: i, y: 10 * 2, width: width - 10, height: -5) // error: cannot convert value of type 'Int' to expected argument type 'Double'
    point.move(i, height) // error: cannot convert value of type 'Int' to expected argument type 'Double'
    draw(x: i, y: height) // error: cannot convert value of type 'Int' to expected argument type 'Double'
}

/// Has no form that accepts all arguments after conversions from integers.
func keep(i: Int, width: Double) {
    resize(width, width) // error: cannot convert value of type 'Double' to expected argument type 'Int'
    label(width, i) // error: no exact matches in call to global function 'label'
    let _: Int = count(i, width) // error: cannot convert value of type 'Double' to expected argument type 'Int'
    let _: Int? = make(i, width) // error: cannot convert value of type 'Double' to expected argument type 'Int'
}

// swiftlint:enable line_length
// swiftformat:enable wrap

/// Compiles, with the conversions that the errors suggest.
func convert(i: Int, j: Int, width: Double, height: Double, point: Point) {
    _ = Point(x: Double(i), y: height)
    _ = Point(x: Double(i * 20), y: height / 2)
    _ = Area(x: Double(i), y: Double(j), width: width, height: 10)
    _ = Area(x: i, y: j, width: 10, height: 10)
    point.move(Double(i), height)
    draw(x: Double(i), y: height)
}
