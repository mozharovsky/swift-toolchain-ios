import Foundation

/// A protocol of the program with a requirement that a class can leave out.
@objc protocol Reporter {
    /// Returns the length of a text.
    func report(_ text: String) -> Int
    /// No class implements this requirement.
    @objc optional func reset()
}

/// A class with a delegate of the SDK and with methods of its own.
class Reader: NSObject, Reporter, XMLParserDelegate {
    /// The sum of all additions.
    @objc dynamic var total = 0
    /// A property that ``total`` depends on.
    @objc var isReady = false
    /// Whether the parser called its delegate.
    var started = false

    /// The SDK declares this method, so the parser has to find it.
    func parserDidStartDocument(_: XMLParser) {
        started = true
    }

    /// The source chooses the name, and the method gets a new selector all the same.
    @objc(sum:with:) func add(_ first: Int, _ second: Int) -> Int {
        total += first + second
        return total
    }

    /// Implements the requirement and shares its selector.
    func report(_ text: String) -> Int {
        text.count
    }

    /// Key-value observing finds this method by its name.
    @objc class func keyPathsForValuesAffectingTotal() -> Set<String> {
        ["isReady"]
    }
}

/// A class with an Objective-C method that a class in the other file overrides.
class Base: NSObject {
    /// The class in the other file overrides this method.
    @objc func title() -> String {
        "base"
    }
}

/// Returns the selectors of the methods that a class itself has.
func selectors(of type: AnyClass) -> [String] {
    var count: UInt32 = 0
    guard let methods = class_copyMethodList(type, &count) else {
        return []
    }
    defer { free(methods) }
    return (0 ..< Int(count)).map { NSStringFromSelector(method_getName(methods[$0])) }
}

/// Returns the names of the properties that a class itself has.
func properties(of type: AnyClass) -> [String] {
    var count: UInt32 = 0
    guard let properties = class_copyPropertyList(type, &count) else {
        return []
    }
    defer { free(properties) }
    return (0 ..< Int(count)).map { String(cString: property_getName(properties[$0])) }
}

/// Whether a selector is the prefix, 32 hexadecimal digits, and an old selector.
func isNew(_ selector: String, for old: String) -> Bool {
    let digits = selector.dropFirst(4).prefix(32)
    return selector == "app_\(digits)_\(old)" && digits.count == 32
        && digits.allSatisfy { $0.isHexDigit && !$0.isUppercase }
}

/// Checks the selectors of the program that contains it.
@main
enum Program {
    /// Checks the selectors and runs the methods.
    static func main() {
        let reader = Reader()
        let parser = XMLParser(data: Data("<a>text</a>".utf8))
        parser.delegate = reader
        precondition(parser.parse() && reader.started && reader.total == 0)
        precondition(reader.add(1, 2) == 3 && (reader as any Reporter).report("four") == 4)
        precondition((reader as any Reporter).reset == nil)

        let methods = selectors(of: Reader.self)
        for old in [
            "sum:with:", "report:", "total", "setTotal:", "isReady", "setIsReady:",
        ] {
            precondition(methods.contains { isNew($0, for: old) } && !methods.contains(old), old)
        }
        precondition(methods.contains("parserDidStartDocument:"))
        precondition(Set(properties(of: Reader.self)) == ["total", "isReady"])
        precondition(#keyPath(Reader.total) == "total")
        precondition(Reader.keyPathsForValuesAffectingValue(forKey: "total") == ["isReady"])

        let challenge = "URLSession:task:didReceiveChallenge:completionHandler:"
        precondition(
            Set(selectors(of: Delegate.self))
                == [challenge, "handleSendMessage:completion:", "init"],
        )
        precondition(Set(selectors(of: LateDelegate.self)) == [challenge, "init"])
        precondition(selectors(of: LoudObserver.self).contains("parserDidStartDocument:"))
        checkInheritedDelegate()

        let title = #selector(Base.title)
        precondition(isNew(NSStringFromSelector(title), for: "title"))
        precondition(Set(selectors(of: Derived.self)) == [NSStringFromSelector(title), "init"])
        precondition(Derived().title() == "derived" && Derived().responds(to: title))
        // Two methods with one name and different types have different selectors.
        precondition(#selector(Other.title) != title)
        checkKeptNames()
    }
}
