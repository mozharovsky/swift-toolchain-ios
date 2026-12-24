import Foundation

/// A protocol whose requirement `Operation` implements with its own method.
@objc protocol Runnable {
    /// The requirement keeps its selector because of `Operation`.
    @objc optional func main()
}

/// `Operation` implements the requirement.
extension Operation: Runnable {}

/// A class whose method overrides the one of the SDK.
class Job: Operation, @unchecked Sendable {
    /// Whether the method ran.
    var didRun = false

    /// The method keeps its selector because of the override.
    override func main() {
        didRun = true
    }
}

/// A class whose method keeps its selector only because of `Operation`.
class Runner: NSObject, Runnable {
    /// The number of runs.
    var runs = 0

    /// `NSObject` can have a hidden method with the selector.
    func main() {
        runs += 1
    }
}

/// A class that overrides the method of the program.
class FastRunner: Runner {
    /// The override shares the selector of `Runner.main()`.
    override func main() {
        runs += 10
    }
}

/// An extension adds the method to an imported class.
extension NSNull: Runnable {
    /// `NSNull` can have a hidden method with the selector.
    func main() {}
}

/// Gives the marked methods of a class their old selectors, as an embedding application does.
///
/// - Parameters:
///   - type: The class with the methods.
///   - imported: The imported class that can have a hidden method with an old selector.
func restoreKeptNames(of type: AnyClass, below imported: AnyClass) {
    for name in selectors(of: type) where name.hasPrefix("app_kept_") {
        let old = Selector(String(name.dropFirst("app_kept_".count)))
        precondition(class_getInstanceMethod(imported, old) == nil)
        guard let method = class_getInstanceMethod(type, Selector(name)) else {
            preconditionFailure("\(type) has no method \(name).")
        }
        class_addMethod(type, old, method_getImplementation(method), method_getTypeEncoding(method))
    }
}

/// Checks the selectors of the implementations of ``Runnable``.
func checkKeptNames() {
    precondition(selectors(of: Job.self).contains("main"))
    for type: AnyClass in [Runner.self, FastRunner.self, NSNull.self] {
        let names = selectors(of: type)
        precondition(names.contains("app_kept_main") && !names.contains("main"))
        restoreKeptNames(of: type, below: type == NSNull.self ? type : NSObject.self)
    }
    let job = Job()
    let runner = Runner()
    let fast = FastRunner()
    for object: any Runnable in [job, runner, fast, NSNull()] {
        precondition(object.main != nil)
        object.main?()
    }
    precondition(job.didRun && runner.runs == 1 && fast.runs == 10)
}
