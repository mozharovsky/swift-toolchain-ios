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
