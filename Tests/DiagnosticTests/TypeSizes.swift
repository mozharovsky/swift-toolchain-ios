// The check compiles this file once for each condition. The compiler must report the error that the
// comment of the branch names in a short form, and no other error. A branch without such a comment
// must compile.

#if ARRAY
    /// A value with an array of more than 4 GiB.
    struct Numbers {
        /// The array needs 8 bytes for each element.
        var elements: [536_870_913 of Int64]
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Numbers>.size }
    // error: type 'Builtin.FixedArray<536870913, Int64>' needs less than 512 MiB

#elseif FIELDS
    /// A field of 1 GB.
    typealias Page = [1_000_000_000 of UInt8]

    /// A value whose fields need 5 GB. A compiler without the patch ends the process at this type.
    struct Book {
        /// The five fields.
        var first: Page, second: Page, third: Page, fourth: Page, fifth: Page

        /// The field after the pages. Its offset does not fit in 32 bits.
        var count = 1
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Book>.size }
    // error: type 'Builtin.FixedArray<1000000000, UInt8>' needs less than 512 MiB

#elseif SUM
    /// A field of 300 MB.
    typealias Page = [300_000_000 of UInt8]

    /// A value whose fields fit and whose size does not.
    struct Book {
        /// The two fields.
        var first: Page, second: Page
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Book>.size }
    // error: type 'Book' needs less than 512 MiB

#elseif TUPLE
    /// A field of 300 MB.
    typealias Page = [300_000_000 of UInt8]

    /// Reads the size of a tuple whose elements fit and whose size does not.
    public func size() -> Int { MemoryLayout<(Page, Page)>.size }
    // error: type needs less than 512 MiB

#elseif ENUM
    /// An enum whose payload fits. The case needs one more byte.
    enum Entry {
        /// The payload has 1 byte less than 512 MiB.
        case text([536_870_911 of UInt8])

        /// The case that needs the byte.
        case empty
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Entry>.size }
    // error: type 'Entry' needs less than 512 MiB

#elseif PAYLOADS
    /// An enum with two payloads that fit. The number of the case needs one more byte.
    enum Entry {
        /// The payload has 1 byte less than 512 MiB.
        case text([536_870_911 of UInt8])

        /// The payload has the same size.
        case picture([536_870_911 of UInt8])
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Entry>.size }
    // error: type 'Entry' needs less than 512 MiB

#elseif CLASS
    /// A field of 500 MB.
    typealias Page = [500_000_000 of UInt8]

    /// A class whose instance needs 4.5 GB.
    final class Book {
        /// The nine fields.
        var first: Page, second: Page, third: Page, fourth: Page, fifth: Page, sixth: Page,
            seventh: Page, eighth: Page, ninth: Page

        /// The check creates no instance.
        init() { fatalError() }
    }

    // error: type 'Book' needs less than 4 GiB

#elseif OPTIONAL
    /// Creates an optional array of 4.9 GB. A compiler without the patch needs almost a minute and
    /// 12 GB of memory for this type.
    public func page() -> Any {
        let page: [70000 of [70000 of UInt8]]? = nil
        return page as Any
    }

    // error: type 'Builtin.FixedArray<70000, InlineArray<70000, UInt8>>' needs less than 512 MiB

#elseif LARGEST
    /// A value of the largest size, which is 1 byte less than 512 MiB.
    struct Page {
        /// All bytes of the value.
        var bytes: [536_870_911 of UInt8]
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Page>.size }
#endif
