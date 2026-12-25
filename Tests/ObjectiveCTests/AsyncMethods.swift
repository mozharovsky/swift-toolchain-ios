import Foundation
import Synchronization

/// An object that counts how many tokens exist.
final class Token: NSObject {
    /// The number of tokens that exist.
    static let count = Atomic(0)

    override init() {
        Token.count.add(1, ordering: .relaxed)
    }

    deinit {
        Token.count.subtract(1, ordering: .relaxed)
    }
}

/// Describes the value that a method received and the actor that the method runs on.
func describe(_ value: some Any, on isolation: (any Actor)?) -> String {
    let actor =
        if let isolation {
            isolation === MainActor.shared ? "main actor" : "other actor"
        } else {
            "no actor"
        }
    isolation?.preconditionIsolated()
    precondition((pthread_main_np() == 1) == (actor == "main actor"))
    return "\(value) on \(actor)"
}

/// Asynchronous methods that Objective-C can call. Each of them runs on the actor of its caller.
class Receiver: NSObject {
    /// Receives a value that Swift passes by address, as the next five methods do.
    @objc func date(_ value: Date) async -> String {
        describe(value.timeIntervalSinceReferenceDate, on: #isolation)
    }

    /// Receives an optional date.
    @objc func optional(_ value: Date?) async -> String {
        describe(value?.timeIntervalSinceReferenceDate ?? 0, on: #isolation)
    }

    /// Receives a URL.
    @objc func url(_ value: URL) async -> String {
        describe(value.path, on: #isolation)
    }

    /// Receives a request.
    @objc func request(_ value: URLRequest) async -> String {
        describe(value.timeoutInterval, on: #isolation)
    }

    /// Receives an index path.
    @objc func indexPath(_ value: IndexPath) async -> String {
        describe(value.count, on: #isolation)
    }

    /// Receives a value of any type.
    @objc func any(_ value: Any) async -> String {
        describe(value, on: #isolation)
    }

    /// Receives a value that Swift passes directly.
    @objc func string(_ value: String) async -> String {
        describe(value, on: #isolation)
    }

    /// Receives values that Swift passes in three ways. The method owns the token.
    @objc func mixed(_ name: String, _: consuming Token, _ value: Date) async -> String {
        describe("\(name) \(value.timeIntervalSinceReferenceDate)", on: #isolation)
    }

    /// Receives a date without an instance.
    @objc static func shared(_ value: Date) async -> String {
        describe(value.timeIntervalSinceReferenceDate, on: #isolation)
    }

    /// Returns a value that Swift passes by address, or throws an error.
    @objc func next(_ value: Date) async throws -> Date {
        guard value > .distantPast else { throw CocoaError(.fileNoSuchFile) }
        return value.addingTimeInterval(1)
    }
}

/// The messages that Objective-C sends to a ``Receiver`` and its class.
@objc protocol Messages {
    /// Receives the description from a method.
    typealias Reply = @Sendable (String) -> Void

    /// Calls the method of the same name.
    func date(_ value: Date, completionHandler: @escaping Reply)

    /// Calls the method of the same name.
    func optional(_ value: Date?, completionHandler: @escaping Reply)

    /// Calls the method of the same name.
    func url(_ value: URL, completionHandler: @escaping Reply)

    /// Calls the method of the same name.
    func request(_ value: URLRequest, completionHandler: @escaping Reply)

    /// Calls the method of the same name.
    func indexPath(_ value: IndexPath, completionHandler: @escaping Reply)

    /// Calls the method of the same name.
    func any(_ value: Any, completionHandler: @escaping Reply)

    /// Calls the method of the same name.
    func string(_ value: String, completionHandler: @escaping Reply)

    /// Calls the method of the same name.
    func mixed(_ name: String, _: Token, _ value: Date, completionHandler: @escaping Reply)

    /// Calls the method of the same name.
    func shared(_ value: Date, completionHandler: @escaping Reply)

    /// Calls the method of the same name.
    func next(_ value: Date, completionHandler: @escaping @Sendable (Date?, (any Error)?) -> Void)
}

/// A delegate whose method has no attribute, but Objective-C calls it.
final class Redirector: NSObject, URLSessionTaskDelegate {
    /// Adds the actor and the status code to the request.
    func urlSession(
        _: URLSession, task _: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
    ) async -> URLRequest? {
        var next = request
        next.httpMethod = describe(response.statusCode, on: #isolation)
        return next
    }
}

/// The values that every check passes.
enum Sample {
    /// A date with a fraction of a second.
    static let date = Date(timeIntervalSinceReferenceDate: 1000.5)

    /// The URL of the request.
    static let url = URL(filePath: "/sample")

    /// A request with a timeout.
    static let request = URLRequest(url: url, timeoutInterval: 7)

    /// The descriptions that the methods return, in the order of the calls.
    static func descriptions(on actor: String) -> [String] {
        ["1000.5", "1000.5", "0.0", "/sample", "7.0", "3", "text", "text", "name 1000.5", "1000.5"]
            .map { "\($0) on \(actor)" }
    }
}

/// Calls each method from Swift. The methods must run on the actor of this function.
func checkCalls(on actor: String) async throws {
    let receiver = Receiver()
    let descriptions = await [
        receiver.date(Sample.date), receiver.optional(Sample.date), receiver.optional(nil),
        receiver.url(Sample.url), receiver.request(Sample.request), receiver.indexPath([1, 2, 3]),
        receiver.any("text"), receiver.string("text"),
        receiver.mixed("name", Token(), Sample.date), Receiver.shared(Sample.date),
    ]
    precondition(descriptions == Sample.descriptions(on: actor), "\(descriptions)")
    let next = try await receiver.next(Sample.date)
    precondition(next == Sample.date.addingTimeInterval(1))
}

/// Sends a message and waits until the method calls its completion handler.
func reply(_ send: (@escaping Messages.Reply) -> Void) async -> String {
    await withCheckedContinuation { continuation in
        send { continuation.resume(returning: $0) }
    }
}

/// Sends each message to an object and to its class. Objective-C passes no actor, so the methods
/// must run on none.
func checkMessages() async throws {
    let object = unsafeBitCast(Receiver(), to: (any Messages).self)
    let type = unsafeBitCast(Receiver.self as AnyObject, to: (any Messages).self)
    let descriptions = await [
        reply { object.date(Sample.date, completionHandler: $0) },
        reply { object.optional(Sample.date, completionHandler: $0) },
        reply { object.optional(nil, completionHandler: $0) },
        reply { object.url(Sample.url, completionHandler: $0) },
        reply { object.request(Sample.request, completionHandler: $0) },
        reply { object.indexPath([1, 2, 3], completionHandler: $0) },
        reply { object.any("text", completionHandler: $0) },
        reply { object.string("text", completionHandler: $0) },
        reply { object.mixed("name", Token(), Sample.date, completionHandler: $0) },
        reply { type.shared(Sample.date, completionHandler: $0) },
    ]
    precondition(descriptions == Sample.descriptions(on: "no actor"), "\(descriptions)")
    let next = await withCheckedContinuation { continuation in
        object.next(Sample.date) { date, _ in continuation.resume(returning: date) }
    }
    precondition(next == Sample.date.addingTimeInterval(1))
    let failure = await withCheckedContinuation { continuation in
        object.next(.distantPast) { _, error in continuation.resume(returning: error != nil) }
    }
    precondition(failure)
}

/// Calls the method of the delegate from Swift and then as a session does.
func checkRedirect(on actor: String) async {
    let redirector = Redirector()
    let task = URLSession.shared.dataTask(with: Sample.url)
    guard
        let response = HTTPURLResponse(
            url: Sample.url, statusCode: 301, httpVersion: nil, headerFields: nil,
        )
    else { preconditionFailure("The response needs a valid status code.") }
    let direct = await redirector.urlSession(
        .shared, task: task, willPerformHTTPRedirection: response, newRequest: Sample.request,
    )
    precondition(direct?.httpMethod == "301 on \(actor)")
    let sent = await withCheckedContinuation { continuation in
        (redirector as any URLSessionTaskDelegate).urlSession?(
            .shared, task: task, willPerformHTTPRedirection: response, newRequest: Sample.request,
        ) { continuation.resume(returning: $0) }
    }
    precondition(sent?.httpMethod == "301 on no actor" && sent?.timeoutInterval == 7)
}

/// An actor that is not the main actor.
actor Worker {
    /// Calls the methods from this actor.
    func check() async throws {
        try await checkCalls(on: "other actor")
        try await checkMessages()
        await checkRedirect(on: "other actor")
    }
}

/// Runs the checks from the main actor, from another actor, and without an actor.
@main
enum AsyncMethods {
    /// Repeats the checks and then waits until every token is destroyed. A call from Objective-C
    /// can release its values after the reply.
    @MainActor static func main() async throws {
        for _ in 0 ..< 100 {
            try await checkCalls(on: "main actor")
            try await checkMessages()
            await checkRedirect(on: "main actor")
            try await Worker().check()
            try await Task { @concurrent in try await checkCalls(on: "no actor") }.value
        }
        for _ in 0 ..< 1000 where Token.count.load(ordering: .relaxed) != 0 {
            try await Task.sleep(for: .milliseconds(10))
        }
        precondition(Token.count.load(ordering: .relaxed) == 0)
    }
}
