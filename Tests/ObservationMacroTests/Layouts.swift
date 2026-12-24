import Observation

#if ERRORS
    /// Makes each marked call an error, because the calls pass an integer.
    func mark(_: String) {}
#else
    /// Stands for the operation that fails at a marked line.
    @inline(never) func mark(_: Int) {}
#endif

/// A class whose observers have different layouts before the call at the marked line.
///
/// The macro moves the observers into its expansion. The compiler still has to place each call at
/// the line in this file. `ObservationMacroPaths.cmake` checks this for each property.
@Observable final class Layouts {
    /// The marked call is the first statement.
    var plain = 0 {
        willSet {
            mark(newValue) // marked
        }
        didSet {
            mark(plain) // marked
        }
    }

    /// Each observer is on one line.
    var observersOnOneLine = 0 {
        willSet { mark(newValue) } // marked
        didSet { mark(observersOnOneLine) } // marked
    }

    /// A statement comes first.
    var twoStatements = 0 {
        willSet {
            print(newValue)
            mark(newValue) // marked
        }
        didSet {
            print(twoStatements)
            mark(twoStatements) // marked
        }
    }

    /// A comment comes first.
    var commentFirst = 0 {
        willSet {
            // The macro leaves this comment out.
            mark(newValue) // marked
        }
        didSet {
            // The macro leaves this comment out.
            mark(commentFirst) // marked
        }
    }

    /// A comment and a blank line come first.
    var blankFirst = 0 {
        willSet {
            // The macro also leaves the blank line out.

            mark(newValue) // marked
        }
        didSet {
            // The macro also leaves the blank line out.

            mark(blankFirst) // marked
        }
    }

    /// A comment stands between two statements.
    var commentBetween = 0 {
        willSet {
            print(newValue)
            // A comment
            mark(newValue) // marked
        }
        didSet {
            print(commentBetween)
            // A comment
            mark(commentBetween) // marked
        }
    }

    /// A blank line stands between two statements.
    var blankBetween = 0 {
        willSet {
            print(newValue)

            mark(newValue) // marked
        }
        didSet {
            print(blankBetween)

            mark(blankBetween) // marked
        }
    }

    /// The block of a `guard` is on one line.
    var guardOnOneLine = 0 {
        willSet {
            guard newValue > 0 else { return }
            mark(newValue) // marked
        }
        didSet {
            guard guardOnOneLine > 0 else { return }
            mark(guardOnOneLine) // marked
        }
    }

    /// The block of an `if` is on one line.
    var ifOnOneLine = 0 {
        willSet {
            if newValue > 9 { print(newValue) }
            mark(newValue) // marked
        }
        didSet {
            if ifOnOneLine > 9 { print(ifOnOneLine) }
            mark(ifOnOneLine) // marked
        }
    }

    /// A closure is on one line.
    var closureOnOneLine = 0 {
        willSet {
            [1].forEach { print($0) }
            mark(newValue) // marked
        }
        didSet {
            [1].forEach { print($0) }
            mark(closureOnOneLine) // marked
        }
    }

    /// The block of an `if` is on several lines.
    var ifOnSeveralLines = 0 {
        willSet {
            if newValue > 9 {
                print(newValue)
            }
            mark(newValue) // marked
        }
        didSet {
            if ifOnSeveralLines > 9 {
                print(ifOnSeveralLines)
            }
            mark(ifOnSeveralLines) // marked
        }
    }

    /// A call is on several lines.
    var callOnSeveralLines = 0 {
        willSet {
            print(
                newValue,
                newValue,
            )
            mark(newValue) // marked
        }
        didSet {
            print(
                callOnSeveralLines,
                callOnSeveralLines,
            )
            mark(callOnSeveralLines) // marked
        }
    }

    /// A comment stands between the braces at the end.
    var commentAfterObserver = 0 {
        willSet {
            mark(newValue) // marked
        } // The end of the first observer
        didSet {
            mark(commentAfterObserver) // marked
        } // The end of the second observer
    }
}
