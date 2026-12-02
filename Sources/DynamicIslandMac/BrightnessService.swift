import Foundation
import AppKit
import CoreGraphics
import IOKit
import IOKit.graphics
import ObjectiveC.runtime

public enum BrightnessKind: String, Equatable {
    case display
    case keyboard
}

public enum BrightnessHelper {
    public static func percent(from normalized: Float) -> Int {
        guard normalized.isFinite else { return 0 }
        let clamped = max(Float(0.0), min(Float(1.0), normalized))
        return Int(round(clamped * 100.0))
    }

    public static func classifySystemDefinedKey(subtype: Int16, data1: Int) -> BrightnessKind? {
        // NX_SUBTYPE_AUX_CONTROL_BUTTONS == 8
        guard subtype == 8 else { return nil }
        let keyCode = (data1 & 0xFFFF0000) >> 16
        let keyState = (data1 & 0xFF00) >> 8
        // 0x0A == NX_KEYDOWN
        guard keyState == 0x0A else { return nil }

        switch keyCode {
        case 2, 3:
            return .display
        case 21, 22, 23:
            return .keyboard
        default:
            return nil
        }
    }
}

public class BrightnessService {
    public static let shared = BrightnessService()

    private typealias DisplayServicesGetBrightnessFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias KeyboardBrightnessFn = @convention(c) (AnyObject, Selector, UInt64) -> Float

    private var displayServicesHandle: UnsafeMutableRawPointer?
    private var displayGetBrightnessFn: DisplayServicesGetBrightnessFn?
    private var didResolveDisplayServices = false

    private var coreBrightnessHandle: UnsafeMutableRawPointer?
    private var keyboardClient: AnyObject?
    private var keyboardBrightnessSel = NSSelectorFromString("brightnessForKeyboard:")
    private var keyboardBrightnessFn: KeyboardBrightnessFn?
    private var didResolveKeyboardClient = false

    private var isMonitoring = false
    private var lastDisplayPercent: Int?
    private var lastKeyboardPercent: Int?
    private var pollTimer: Timer?
    private var globalKeyMonitor: Any?
    private var localKeyMonitor: Any?
    private var changeHandler: ((_ kind: BrightnessKind, _ percent: Int) -> Void)?

    private init() {}

    deinit {
        stopMonitoring()
    }

    public func getDisplayBrightnessPercent() -> Int? {
        resolveDisplayServicesIfNeeded()
        if let fn = displayGetBrightnessFn {
            var level: Float = 0.0
            let displayID = CGMainDisplayID()
            if fn(displayID, &level) == 0 {
                return BrightnessHelper.percent(from: level)
            }
        }
        return getIOKitDisplayBrightnessPercent()
    }

    public func getKeyboardBrightnessPercent() -> Int? {
        resolveKeyboardClientIfNeeded()
        guard let client = keyboardClient, let fn = keyboardBrightnessFn else {
            return nil
        }
        let level = fn(client, keyboardBrightnessSel, 1)
        guard level.isFinite, level >= 0.0 else { return nil }
        return BrightnessHelper.percent(from: level)
    }

    public func startMonitoring(onChange: @escaping (_ kind: BrightnessKind, _ percent: Int) -> Void) {
        guard !isMonitoring else { return }
        isMonitoring = true
        self.changeHandler = onChange

        // Establish initial baseline without firing HUD banners on launch.
        self.lastDisplayPercent = getDisplayBrightnessPercent()
        self.lastKeyboardPercent = getKeyboardBrightnessPercent()

        let handleKeyEvent: (NSEvent) -> Void = { [weak self] event in
            guard event.type == .systemDefined,
                  let kind = BrightnessHelper.classifySystemDefinedKey(subtype: event.subtype.rawValue, data1: event.data1) else {
                return
            }
            for delay in [0.05, 0.16] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    self?.checkSpecificBrightnessChange(kind: kind)
                }
            }
        }

        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .systemDefined, handler: handleKeyEvent)
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .systemDefined) { event in
            handleKeyEvent(event)
            return event
        }

        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkBrightnessChanges()
        }
    }

    public func stopMonitoring() {
        guard isMonitoring else { return }
        isMonitoring = false
        pollTimer?.invalidate()
        pollTimer = nil
        if let g = globalKeyMonitor {
            NSEvent.removeMonitor(g)
            globalKeyMonitor = nil
        }
        if let l = localKeyMonitor {
            NSEvent.removeMonitor(l)
            localKeyMonitor = nil
        }
        changeHandler = nil
    }

    private func checkBrightnessChanges() {
        checkSpecificBrightnessChange(kind: .display)
        checkSpecificBrightnessChange(kind: .keyboard)
    }

    private func checkSpecificBrightnessChange(kind: BrightnessKind) {
        guard isMonitoring else { return }
        switch kind {
        case .display:
            guard let current = getDisplayBrightnessPercent() else { return }
            if let prev = lastDisplayPercent {
                if current != prev {
                    lastDisplayPercent = current
                    changeHandler?(.display, current)
                }
            } else {
                lastDisplayPercent = current
            }
        case .keyboard:
            guard let current = getKeyboardBrightnessPercent() else { return }
            if let prev = lastKeyboardPercent {
                if current != prev {
                    lastKeyboardPercent = current
                    changeHandler?(.keyboard, current)
                }
            } else {
                lastKeyboardPercent = current
            }
        }
    }

    private func resolveDisplayServicesIfNeeded() {
        guard !didResolveDisplayServices else { return }
        didResolveDisplayServices = true
        let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
        guard let handle = dlopen(path, RTLD_LAZY) else { return }
        displayServicesHandle = handle
        if let sym = dlsym(handle, "DisplayServicesGetBrightness") {
            displayGetBrightnessFn = unsafeBitCast(sym, to: DisplayServicesGetBrightnessFn.self)
        }
    }

    private func resolveKeyboardClientIfNeeded() {
        guard !didResolveKeyboardClient else { return }
        didResolveKeyboardClient = true
        let path = "/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness"
        guard let handle = dlopen(path, RTLD_LAZY) else { return }
        coreBrightnessHandle = handle
        guard let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type,
              let method = class_getInstanceMethod(cls, keyboardBrightnessSel) else {
            return
        }
        let imp = method_getImplementation(method)
        keyboardBrightnessFn = unsafeBitCast(imp, to: KeyboardBrightnessFn.self)
        keyboardClient = cls.init()
    }

    private func getIOKitDisplayBrightnessPercent() -> Int? {
        var iterator: io_iterator_t = 0
        guard let matching = IOServiceMatching("IODisplayConnect") else { return nil }
        let port: mach_port_t
        if #available(macOS 12.0, *) {
            port = kIOMainPortDefault
        } else {
            port = kIOMasterPortDefault
        }
        guard IOServiceGetMatchingServices(port, matching, &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var service = IOIteratorNext(iterator)
        while service != 0 {
            var brightness: Float = 0.0
            let err = IODisplayGetFloatParameter(service, 0, kIODisplayBrightnessKey as CFString, &brightness)
            IOObjectRelease(service)
            if err == kIOReturnSuccess {
                return BrightnessHelper.percent(from: brightness)
            }
            service = IOIteratorNext(iterator)
        }
        return nil
    }
}
