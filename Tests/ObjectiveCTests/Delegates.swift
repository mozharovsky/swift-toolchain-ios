import Foundation
import Intents

/// A class with asynchronous methods for requirements of the SDK.
class Delegate: NSObject, URLSessionTaskDelegate, INSendMessageIntentHandling {
    /// Implements an optional requirement whose completion handler takes two values.
    func urlSession(
        _: URLSession, task _: URLSessionTask, didReceive _: URLAuthenticationChallenge,
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        (.performDefaultHandling, nil)
    }

    /// Implements a requirement that every class needs.
    func handle(intent _: INSendMessageIntent) async -> INSendMessageIntentResponse {
        INSendMessageIntentResponse(code: .success, userActivity: nil)
    }
}

/// A class that leaves out the optional requirements.
class EmptyDelegate: NSObject, URLSessionTaskDelegate {}

/// A class that adds a method for an optional requirement of its superclass.
class LateDelegate: EmptyDelegate {
    /// Implements the requirement although Swift does not connect the two.
    @objc func urlSession(
        _: URLSession, task _: URLSessionTask, didReceive _: URLAuthenticationChallenge,
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        (.performDefaultHandling, nil)
    }
}

/// A class whose methods have the selectors of a delegate protocol and other Swift names. The
/// subclass in another file adopts the protocol.
class DocumentCounter: NSObject {
    /// The number of documents.
    var documents = 0

    /// The parser has to find this method.
    @objc(parserDidEndDocument:) func finish(_: XMLParser) {
        documents += 1
    }

    /// The types do not fit, so the parser must not find this method.
    @objc(parser:foundCharacters:) func add(_: XMLParser, _ count: Int) {
        documents += count
    }
}

/// Parses a document with a delegate that inherits its methods.
func checkInheritedDelegate() {
    let delegate = DocumentDelegate()
    let parser = XMLParser(data: Data("<a>text</a>".utf8))
    parser.delegate = delegate
    precondition(parser.parse() && delegate.documents == 1)
}

/// A protocol of the program that declares a requirement of an SDK protocol again.
@objc protocol ParserObserver: XMLParserDelegate {
    /// The SDK defines the types of this requirement, so a class can leave it out.
    @objc optional func parserDidStartDocument(_ parser: XMLParser)
}

/// A class that leaves out the requirement.
class QuietObserver: NSObject, ParserObserver {}

/// A class that implements the requirement.
class LoudObserver: NSObject, ParserObserver {
    /// The SDK looks for this method.
    func parserDidStartDocument(_: XMLParser) {}
}
