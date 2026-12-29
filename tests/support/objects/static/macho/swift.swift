// A Swift function and type, whose metadata only the runtime of an image that dyld loads can register.
public struct Counted {
    public var value: Int
}

@_cdecl("swift_answer")
public func answer() -> Int {
    return Counted(value: 42).value
}
