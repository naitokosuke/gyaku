#if canImport(AppKit)
import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import GyakuCore

final class GyakuApp {
    let config: Config

    var tap: CFMachPort?
    var tapSource: CFRunLoopSource?
    var signalSources: [DispatchSourceSignal] = []

    init(config: Config) {
        self.config = config
    }

    func run() -> Never {
        handleSignals()

        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if !AXIsProcessTrustedWithOptions(options) {
            logMessage("waiting for Accessibility permission")
        }
        updateTap()

        // Follow the Accessibility permission every second.
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.updateTap()
        }
        RunLoop.main.add(timer, forMode: .common)
        RunLoop.main.run()
        exit(0)
    }

    // MARK: Event tap

    /// Creates the tap once Accessibility is granted, and removes it as soon
    /// as the permission is gone.
    func updateTap() {
        let trusted = AXIsProcessTrusted()
        if trusted && tap == nil {
            createTap()
        } else if !trusted && tap != nil {
            logMessage("Accessibility permission was removed, stopping the event tap")
            removeTap()
        }
    }

    /// A session tap appended after the others, as in Scroll Reverser: it
    /// sees the scrolling that other apps post too, and handles events after
    /// any other tap that changes them.
    func createTap() {
        let mask: CGEventMask = 1 << CGEventType.scrollWheel.rawValue
        let me = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .tailAppendEventTap,
                                           options: .defaultTap, eventsOfInterest: mask,
                                           callback: tapCallback, userInfo: me) else {
            logMessage("could not create the event tap")
            return
        }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        tap = port
        tapSource = source
        logMessage("event tap started")
    }

    func removeTap() {
        if let port = tap {
            CGEvent.tapEnable(tap: port, enable: false)
            CFMachPortInvalidate(port)
        }
        if let source = tapSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        tap = nil
        tapSource = nil
    }

    func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // These are control messages, not events, so they are handled
            // before anything reads the event.
            if let port = tap { CGEvent.tapEnable(tap: port, enable: true) }
            logMessage("event tap was disabled by macOS, enabled it again")
            return Unmanaged.passUnretained(event)
        case .scrollWheel:
            break
        default:
            return Unmanaged.passUnretained(event)
        }

        let scroll = Scroll(
            isContinuous: event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0,
            systemIsNatural: NSEvent(cgEvent: event)?.isDirectionInvertedFromDevice ?? false,
            isPosted: event.getIntegerValueField(.eventSourceUnixProcessID) != 0)
        let reversal = config.reversal(for: scroll)
        if config.diagnostics { logEvent(event: event, scroll: scroll, reversal: reversal) }

        if reversal.vertical {
            negate(event, line: .scrollWheelEventDeltaAxis1,
                   fixed: .scrollWheelEventFixedPtDeltaAxis1, point: .scrollWheelEventPointDeltaAxis1)
        }
        if reversal.horizontal {
            negate(event, line: .scrollWheelEventDeltaAxis2,
                   fixed: .scrollWheelEventFixedPtDeltaAxis2, point: .scrollWheelEventPointDeltaAxis2)
        }
        return Unmanaged.passUnretained(event)
    }

    /// Negates one axis. All three deltas are read first. The line delta is
    /// written first, because writing it makes macOS recompute the other two
    /// from it, which would lose the fine values of smooth scrolling; then
    /// the fixed-point and point deltas are written over that.
    func negate(_ event: CGEvent, line: CGEventField, fixed: CGEventField, point: CGEventField) {
        let lineDelta = event.getIntegerValueField(line)
        let fixedDelta = event.getDoubleValueField(fixed)
        let pointDelta = event.getIntegerValueField(point)
        event.setIntegerValueField(line, value: -lineDelta)
        event.setDoubleValueField(fixed, value: -fixedDelta)
        event.setIntegerValueField(point, value: -pointDelta)
    }

    /// One line per scroll event for checking gyaku on a real Mac.
    func logEvent(event: CGEvent, scroll: Scroll, reversal: Reversal) {
        let pid = event.getIntegerValueField(.eventSourceUnixProcessID)
        let dy = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
        let dx = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)
        let action: String
        switch (reversal.vertical, reversal.horizontal) {
        case (true, true): action = "reverse both"
        case (true, false): action = "reverse vertical"
        case (false, true): action = "reverse horizontal"
        case (false, false): action = "pass"
        }
        logMessage("scroll continuous=\(scroll.isContinuous) systemNatural=\(scroll.systemIsNatural) "
            + "pid=\(pid) dy=\(dy) dx=\(dx) -> \(action)")
    }

    // MARK: Exit

    func handleSignals() {
        for sig in [SIGTERM, SIGINT, SIGHUP] {
            signal(sig, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            source.setEventHandler { [weak self] in
                self?.removeTap()
                logMessage("stopped")
                exit(0)
            }
            source.resume()
            signalSources.append(source)
        }
    }
}

private func tapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                         refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let app = Unmanaged<GyakuApp>.fromOpaque(refcon).takeUnretainedValue()
    // NSEvent(cgEvent:) returns an autoreleased object, and the run loop of
    // a process without NSApplication drains no pool of its own.
    return autoreleasepool { app.handle(type: type, event: event) }
}
#endif
