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
