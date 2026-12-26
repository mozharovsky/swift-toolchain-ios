/// A class instance that a call must keep alive.
final class Resource {
    /// The number of instances that exist.
    nonisolated(unsafe) static var count = 0

    /// Counts the new instance. The program prints the count during and after a call.
    init() {
        Resource.count += 1
    }

    /// Counts the end of the instance. After an end during the call, the first count is too low.
    deinit {
        Resource.count -= 1
    }
}

/// An owner of the only stored reference to an instance.
final class Owner {
    /// The owner that ``replaceResource(during:)`` changes.
    nonisolated(unsafe) static let shared = Owner()

    /// The instance that the call replaces.
    var resource = Resource()
}

/// Replaces the instance of the shared owner and returns the number of instances that exist then.
///
/// The compiler must not specialize the function. It then passes the address of a value.
@_optimize(none)
func replaceResource<Value>(during _: Value) -> Int {
    Owner.shared.resource = Resource()
    return Resource.count
}

/// Passes the instance of an owner to a call that releases the owner's reference.
///
/// - Returns: The number of instances that exist before the call returns. The replaced instance
///   counts, because it is an argument of the call.
@inline(never)
func countDuringCall(_ owner: Owner) -> Int {
    replaceResource(during: owner.resource)
}

/// Inserts a string at the start of its own copy.
///
/// The standard library takes the inserted string by address and does not specialize the call. The
/// text has to be too long for a string without storage on the heap.
@inline(never)
func doubled(_ text: StaticString) -> String {
    let string = text.description.uppercased()
    var result = string
    result.insert(contentsOf: string, at: result.startIndex)
    return result
}

print(countDuringCall(Owner.shared), Resource.count)
print(doubled("a string on the heap"))
