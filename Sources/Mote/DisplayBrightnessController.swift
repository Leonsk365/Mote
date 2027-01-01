import CoreGraphics
import Darwin
import Foundation

/// Controls only built-in displays. External displays retain the opaque black
/// overlay; Mote does not send unsupported DDC commands to third-party hardware.
@MainActor
final class DisplayBrightnessController {
    private typealias GetBrightness = @convention(c) (
        CGDirectDisplayID, UnsafeMutablePointer<Float>
    ) -> Int32
    private typealias SetBrightness = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let savedBrightnessKey = "screenCleaningOriginalBrightness"

    private let getBrightness: GetBrightness?
    private let setBrightness: SetBrightness?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let handle = dlopen(
            "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",
            RTLD_LAZY
        ), let getSymbol = dlsym(handle, "DisplayServicesGetBrightness"),
           let setSymbol = dlsym(handle, "DisplayServicesSetBrightness") else {
            getBrightness = nil
            setBrightness = nil
            return
        }
        getBrightness = unsafeBitCast(getSymbol, to: GetBrightness.self)
        setBrightness = unsafeBitCast(setSymbol, to: SetBrightness.self)
    }

    @discardableResult
    func dimForCleaning() -> Bool {
        guard let getBrightness, let setBrightness else { return false }
        // Recover an interrupted session before taking a new brightness snapshot.
        if defaults.dictionary(forKey: Self.savedBrightnessKey) != nil {
            guard restore() else { return false }
        }

        var originals: [String: Double] = [:]
        for display in Self.activeBuiltInDisplays() {
            var value: Float = 0
            guard getBrightness(display, &value) == 0, value.isFinite else { continue }
            originals[String(display)] = Double(min(1, max(0, value)))
        }
        guard !originals.isEmpty else { return false }

        // Save before changing hardware so the next launch can recover even if
        // the process is killed during the first brightness write.
        defaults.set(originals, forKey: Self.savedBrightnessKey)
        var changedAnyDisplay = false
        for (key, _) in originals {
            guard let display = CGDirectDisplayID(key) else { continue }
            if setBrightness(display, 0) == 0 { changedAnyDisplay = true }
        }
        if !changedAnyDisplay { _ = restore() }
        return changedAnyDisplay
    }

    /// Returns false when a saved value could not be restored. The saved values
    /// are retained in that case so another launch can retry.
    @discardableResult
    func restore() -> Bool {
        guard let setBrightness,
              let originals = defaults.dictionary(forKey: Self.savedBrightnessKey) as? [String: Double],
              !originals.isEmpty else {
            defaults.removeObject(forKey: Self.savedBrightnessKey)
            return true
        }

        var restoredAll = true
        for (key, value) in originals {
            guard let display = CGDirectDisplayID(key), value.isFinite else { continue }
            if setBrightness(display, Float(min(1, max(0, value)))) != 0 {
                restoredAll = false
            }
        }
        if restoredAll { defaults.removeObject(forKey: Self.savedBrightnessKey) }
        return restoredAll
    }

    private static func activeBuiltInDisplays() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return [] }
        return displays.prefix(Int(count)).filter { CGDisplayIsBuiltin($0) != 0 }
    }
}
