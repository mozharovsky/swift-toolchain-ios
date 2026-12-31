// The check compiles this file once for each condition. The compiler must report the error that the
// comment of the branch names in a short form, and no other error. A branch without such a comment
// must compile. Other comments name options for the branch and the source line that the error
// quotes.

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
    /// The type of the first element in the tuple of `size()`. It has 1 byte less than 512 MiB.
    typealias Page = [536_870_911 of UInt8]

    /// Reads the size of a tuple whose elements fit and whose size does not.
    public func size() -> Int { MemoryLayout<(Page, Int)>.size }
    // error: type '(InlineArray<536870911, UInt8>, Int)' needs less than 512 MiB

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

#elseif LIMITARRAY
    /// A value with an array of 64 MiB.
    struct Page {
        /// All bytes of the value.
        var bytes: [67_108_864 of UInt8]
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Page>.size }
    // options: -type-size-limit 67108864
    // error: type 'Builtin.FixedArray<67108864, UInt8>' needs less than 64 MiB
    // line: var bytes: [67_108_864 of UInt8]

#elseif LIMITSUM
    /// A field of 40 MB.
    typealias Page = [40_000_000 of UInt8]

    /// A value whose fields fit and whose size does not.
    struct Book {
        /// The two fields.
        var first: Page, second: Page
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Book>.size }
    // options: -type-size-limit 67108864
    // error: type 'Book' needs less than 64 MiB
    // line: struct Book {

#elseif LIMITENUM
    /// An enum whose payload fits. The case needs one more byte.
    enum Entry {
        /// The payload has 1 byte less than 64 MiB.
        case text([67_108_863 of UInt8])

        /// The case that needs the byte.
        case empty
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Entry>.size }
    // options: -type-size-limit 67108864
    // error: type 'Entry' needs less than 64 MiB
    // line: enum Entry {

#elseif LIMITPAYLOADS
    /// An enum with two payloads that fit. The number of the case needs one more byte.
    enum Entry {
        /// The payload has 1 byte less than 64 MiB.
        case text([67_108_863 of UInt8])

        /// The payload has the same size.
        case picture([67_108_863 of UInt8])
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Entry>.size }
    // options: -type-size-limit 67108864
    // error: type 'Entry' needs less than 64 MiB
    // line: enum Entry {

#elseif LIMITCLASS
    /// A field of 40 MB.
    typealias Page = [40_000_000 of UInt8]

    /// A class whose fields fit and whose instance does not.
    final class Book {
        /// The two fields.
        var first: Page, second: Page

        /// The check creates no instance.
        init() { fatalError() }
    }

    // options: -type-size-limit 67108864
    // error: type 'Book' needs less than 64 MiB
    // line: final class Book {

#elseif LIMITBYTES
    /// Reads the size of an array with a limit that is no whole number of MiB.
    public func size() -> Int { MemoryLayout<[1000 of UInt8]>.size }
    // options: -type-size-limit 1000
    // error: type 'Builtin.FixedArray<1000, UInt8>' needs less than 1000 bytes
    // line: public func size() -> Int { MemoryLayout<[1000 of UInt8]>.size }

#elseif LIMITTUPLE
    /// The type of the first element in the tuple of `size()`. It has 1 byte less than 64 MiB.
    typealias Page = [67_108_863 of UInt8]

    /// Reads the size of a local variable whose elements fit and whose size does not.
    public func size() -> Int {
        let pages: (Page, Int)? = nil
        return MemoryLayout.size(ofValue: pages)
    }

    // options: -type-size-limit 67108864
    // error: type '(InlineArray<67108863, UInt8>, Int)' needs less than 64 MiB
    // line: let pages: (Page, Int)? = nil

#elseif LIMITLIBRARY
    /// The type that `size()` reads. The error is about `Optional`, which the source does not
    /// declare, so it has to quote the field.
    struct Page {
        /// An array with 1 byte less than 64 MiB. The optional needs one more byte.
        var bytes: [67_108_863 of UInt8]?
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Page>.size }
    // options: -type-size-limit 67108864
    // error: type 'Optional<InlineArray<67108863, UInt8>>' needs less than 64 MiB
    // line: var bytes: [67_108_863 of UInt8]?

#elseif LIMITGENERIC
    /// Reads the size of an array whose elements the caller chooses.
    @inline(never)
    func size<Value>(of _: Value.Type) -> Int {
        let page: [67_108_864 of Value]? = nil
        return MemoryLayout.size(ofValue: page)
    }

    /// Specializes the function. No variable in the source has the type of the error.
    public func size() -> Int { size(of: UInt8.self) }
    // options: -type-size-limit 67108864
    // error: type 'Builtin.FixedArray<67108864, UInt8>' needs less than 64 MiB
    // line: let page: [67_108_864 of Value]? = nil

#elseif LIMITFITS
    /// A value of the largest size that the limit permits.
    struct Page {
        /// All bytes of the value.
        var bytes: [67_108_863 of UInt8]
    }

    /// Reads the size, so the compiler lays out the type.
    public func size() -> Int { MemoryLayout<Page>.size }
    // options: -type-size-limit 67108864

#elseif LIMITTEXT
    /// The limit is no number, so the compiler does not start.
    public func size() -> Int { 0 }
    // options: -type-size-limit 64M
    // error: invalid value '64M' in '-type-size-limit 64M'
#endif
