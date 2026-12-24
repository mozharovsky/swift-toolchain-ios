import Observation

/// A class with one error in each observer. The check compiles this file in several folders, so the
/// class is private.
@Observable private final class Model {
    /// The property whose observers the macro moves into its expansion.
    var count = 0 {
        willSet {
            let text: Int = "willSet"
        }
        didSet {
            let text: Int = "didSet"
        }
    }
}
