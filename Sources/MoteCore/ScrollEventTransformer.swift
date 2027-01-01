import Foundation

/// Pure scroll-wheel rules, kept separate from Quartz so they can be tested.
public enum ScrollEventTransformer {
    /// Traditional wheel mice emit discrete events. Trackpads and Magic Mouse
    /// normally emit continuous events and are intentionally left untouched.
    public static func shouldHandle(isContinuous: Int64) -> Bool {
        isContinuous == 0
    }

    /// Avoid trapping on Int64.min even for malformed synthetic events.
    public static func negated(_ value: Int64) -> Int64 {
        value == Int64.min ? Int64.max : -value
    }
}
