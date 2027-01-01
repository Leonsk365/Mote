import CoreGraphics
import Foundation
import MoteCore

private func moteScrollEventCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let manager = Unmanaged<ScrollReverser>.fromOpaque(userInfo).takeUnretainedValue()
    return manager.handleEvent(type: type, event: event)
}

final class ScrollReverser {
    var isEnabled = true
    var invertVertical = true
    var invertHorizontal = false
    var onFailure: (() -> Void)?

    private(set) var isRunning = false
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    @discardableResult
    func start() -> Bool {
        stop()
        guard isEnabled else { return true }

        let mask = CGEventMask(1) << CGEventMask(CGEventType.scrollWheel.rawValue)
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: moteScrollEventCallback,
            userInfo: context
        ) else {
            DispatchQueue.main.async { [weak self] in self?.onFailure?() }
            return false
        }

        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            DispatchQueue.main.async { [weak self] in self?.onFailure?() }
            return false
        }

        eventTap = tap
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        isRunning = true
        return true
    }

    func stop() {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            CFMachPortInvalidate(eventTap)
        }
        runLoopSource = nil
        eventTap = nil
        isRunning = false
    }

    fileprivate func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if isEnabled, let eventTap { CGEvent.tapEnable(tap: eventTap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        guard type == .scrollWheel, isEnabled else { return Unmanaged.passUnretained(event) }
        guard ScrollEventTransformer.shouldHandle(
            isContinuous: event.getIntegerValueField(.scrollWheelEventIsContinuous)
        ) else {
            return Unmanaged.passUnretained(event)
        }

        if invertVertical { negateAxis(1, in: event) }
        if invertHorizontal { negateAxis(2, in: event) }
        return Unmanaged.passUnretained(event)
    }

    private func negateAxis(_ axis: Int, in event: CGEvent) {
        let fields: [CGEventField] = axis == 1
            ? [.scrollWheelEventDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventPointDeltaAxis1]
            : [.scrollWheelEventDeltaAxis2, .scrollWheelEventFixedPtDeltaAxis2, .scrollWheelEventPointDeltaAxis2]
        for field in fields {
            let value = event.getIntegerValueField(field)
            if value != 0 {
                event.setIntegerValueField(field, value: ScrollEventTransformer.negated(value))
            }
        }
    }

    deinit { stop() }
}
