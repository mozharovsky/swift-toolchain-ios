/// The type of the optional member in the chains.
struct Page {
    /// The member that a chain reads after another missing member.
    var title: String
}

/// The type without the member `missing`.
struct Book {
    /// The optional member that a chain reads before a missing member.
    var page: Page?
}

/// Reads a missing member before `?.` where nothing else gives the chain a type. The compiler must
/// name the missing member and not lose the text of the error.
func chains(book: Book, books: [Book]) {
    let count = book.missing?.count // error: value of type 'Book' has no member 'missing'
    print(book.missing?.count) // error: value of type 'Book' has no member 'missing'
    print("\(book.missing?.count)") // error: value of type 'Book' has no member 'missing'
    let pair = (book.missing?.count, 1) // error: value of type 'Book' has no member 'missing'
    let value = book.missing()?.count // error: value of type 'Book' has no member 'missing'
    let title = book.missing?.page?.title // error: value of type 'Book' has no member 'missing'
    let length = book.page?.missing?.count // error: value of type 'Page' has no member 'missing'
    let shared = Book.missing?.count // error: type 'Book' has no member 'missing'
    let first = book.missing?[0] // error: value of type 'Book' has no member 'missing'
    let page = books.missing?.page // error: value of type '[Book]' has no member 'missing'
}

/// The type whose property and method share a name, as `url` of `URLComponents` in Foundation.
struct Link {
    /// The value that the calls unwrap.
    var target: Int?

    // swiftlint:disable implicitly_unwrapped_optional

    /// The value that the compiler unwraps itself.
    var number: Int!

    // swiftlint:enable implicitly_unwrapped_optional

    /// The second declaration with the name. The compiler has to choose one of the two.
    func target(from base: Int?) -> Int? {
        base
    }
}

// The error depends on `!`, so the calls cannot unwrap in another way.
// swiftlint:disable force_unwrapping

/// Passes an unwrapped value to a function that does not exist.
func forcedArguments(link: Link) {
    Book.missing.open(link.target!) // error: type 'Book' has no member 'missing'
    let result = Book.missing.open(link.target!) // error: type 'Book' has no member 'missing'
    Book.missing(link.target!) // error: type 'Book' has no member 'missing'
}

/// Passes a value that the compiler unwraps itself to a function that does not exist.
func implicitArguments(book: Book, link: Link) {
    Book.missing(link.number) // error: type 'Book' has no member 'missing'
    book.missing(link.number) // error: value of type 'Book' has no member 'missing'
}

// swiftlint:enable force_unwrapping

/// A wrapper without conditions, like `Published` of Combine.
@propertyWrapper struct Kept<Value> {
    /// The value that the initializer takes.
    var wrappedValue: Value

    /// Keeps the initial value of a property.
    init(wrappedValue: Value) {
        self.wrappedValue = wrappedValue
    }
}

/// The condition of the wrappers that keep an object.
protocol Model: AnyObject {}

/// A wrapper that evaluates the initial value later, like `StateObject` of SwiftUI.
@propertyWrapper struct Owned<Object: Model> {
    /// The object of the first evaluation.
    let wrappedValue: Object

    /// Creates the object of a property.
    init(wrappedValue: @autoclosure @escaping () -> Object) {
        self.wrappedValue = wrappedValue()
    }
}

/// A wrapper that takes the object itself, like `ObservedObject` of SwiftUI.
@propertyWrapper struct Observed<Object: Model> {
    /// The object that the initializer takes.
    let wrappedValue: Object

    /// Keeps the object of a property.
    init(wrappedValue: Object) {
        self.wrappedValue = wrappedValue
    }
}

/// A wrapper with a second initializer, like `GestureState` and `ScaledMetric` of SwiftUI.
@propertyWrapper struct Scaled<Value: BinaryFloatingPoint> {
    /// The value that the initializers take.
    let wrappedValue: Value

    /// Keeps the initial value of a property.
    init(wrappedValue: Value) {
        self.wrappedValue = wrappedValue
    }

    /// Multiplies the initial value of a property.
    init(wrappedValue: Value, by factor: Value) {
        self.wrappedValue = wrappedValue * factor
    }
}

/// The object whose shared value the properties get wrong.
final class Store: Model {}

/// Gives wrapped properties an initial value that does not exist. The compiler compares the type of
/// each wrapper with the type of the value and must still name what is missing.
struct Screen {
    /// A constant with an error. The error belongs only here and not to the property below.
    static let best = Book.missing // error: type 'Book' has no member 'missing'

    /// A property that starts with the constant. Swift 6.4 adds a useless error here.
    @Kept var favorite = Screen.best

    /// A missing member of a type.
    @Kept var count = Book.missing // error: type 'Book' has no member 'missing'

    /// A call of a missing function.
    @Kept var pages = Book.missing() // error: type 'Book' has no member 'missing'

    /// A missing member in a property with a type.
    @Kept var number: Int = Book.missing // error: type 'Book' has no member 'missing'

    /// A missing member before another member.
    @Kept var name = Book().missing.first // error: value of type 'Book' has no member 'missing'

    /// An unknown name. Swift 6.4 reports it and adds a useless error.
    @Kept var title = absent // error: cannot find 'absent' in scope

    /// A missing member under two wrappers.
    @Kept @Kept var index = Book.missing // error: type 'Book' has no member 'missing'

    /// An unknown name under two wrappers.
    @Kept @Kept var state = absent // error: cannot find 'absent' in scope

    /// A missing member as an object that the wrapper creates later.
    @Owned var store = Store.missing // error: type 'Store' has no member 'missing'

    /// An unknown type as an object that the wrapper creates later.
    @Owned var cache = Absent() // error: cannot find 'Absent' in scope

    /// A missing member as an object.
    @Observed var model = Store.missing // error: type 'Store' has no member 'missing'

    /// An unknown type as an object.
    @Observed var other = Absent() // error: cannot find 'Absent' in scope

    /// A missing member under a wrapper with two initializers.
    @Scaled var width = Book.missing // error: type 'Book' has no member 'missing'

    /// An unknown name under a wrapper with two initializers.
    @Scaled var height = absent // error: cannot find 'absent' in scope

    /// A missing member under a wrapper with an argument, which Swift 6.4 names too.
    @Scaled(by: 2) var depth = Book.missing // error: type 'Book' has no member 'missing'
}
