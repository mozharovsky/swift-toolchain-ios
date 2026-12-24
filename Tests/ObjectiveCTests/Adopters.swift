import Foundation

/// A class without a method for a requirement of the other file.
class Adopter: NSObject, Sized {} // error

/// A class without methods for a protocol that no imported class adopts.
class Waiting: NSObject, Finishing {}
