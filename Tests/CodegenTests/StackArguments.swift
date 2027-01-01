// `StackArguments.cmake` reads the comments that start with "sizes of". Each one has the sizes of
// the stack arguments of a function's calls, without the calls that pass no stack arguments.

// sizes of different: 8 16
/// Ends with one of two calls that differ only in their stack arguments. LLVM must not merge them.
@_silgen_name("different")
public func different(
    _ isShort: Bool,
    _ format: UnsafePointer<CChar>,
    _ first: Int,
    _ second: Int,
) {
    if isShort {
        recordOne(format, first)
    } else {
        recordTwo(format, first, second)
    }
}

// sizes of forward: 16
/// Ends with a call that reuses the stack arguments of its caller.
@_silgen_name("forward")
public func forward(
    _ a: Int,
    _ b: Int,
    _ c: Int,
    _ d: Int,
    _ e: Int,
    _ f: Int,
    _ g: Int,
    _ h: Int,
    _ i: Int,
    _ j: Int,
) {
    readTen(a, b, c, d, e, f, g, h, i, j)
}

// sizes of readBuffer: 16
/// Uses `readBuffer`, whose stack frame has a size that only the running program knows.
@_silgen_name("dynamic")
public func dynamic(_ count: Int) {
    readBuffer(count)
}

// sizes of bytes: 3
/// Passes arguments that are smaller than 8 bytes.
@_silgen_name("bytes")
public func bytes(_ value: Int8) {
    readPointer(nil)
    readBytes(1, 2, 3, 4, 5, 6, 7, 8, value, 2, 3)
    readPointer(nil)
}

// sizes of registers: none
/// Has calls without stack arguments.
@_silgen_name("registers")
public func registers() {
    readPointer(nil)
    readPointer(nil)
}

// sizes of assembly: no record
/// Has a call that the compiler does not see, so the sizes of all its calls are unknown.
@_silgen_name("assembly")
public func assembly() {
    readFromAssembly()
    readTen(1, 2, 3, 4, 5, 6, 7, 8, 9, 10)
}

// sizes of harmless: 16
/// Has inline assembly that the compiler knows, so the sizes stay known.
@_silgen_name("harmless")
public func harmless() {
    doNothing()
    readTen(1, 2, 3, 4, 5, 6, 7, 8, 9, 10)
}
