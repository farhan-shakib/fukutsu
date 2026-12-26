import Foundation
import IOKit.hid

/// Watches the angle of a MacBook's screen. Apple doesn't document this sensor:
/// where it is missing or stops answering, there are simply no tilts.
@MainActor
final class Hinge {
    /// A quick tilt, in degrees a second.
    var onTilt: ((Double) -> Void)?
    var read: () -> Int? = { Hinge.angle() }

    private static let sensor: IOHIDDevice? = {
        let m = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(m, [kIOHIDDeviceUsagePageKey: 0x20, kIOHIDDeviceUsageKey: 0x8a] as CFDictionary)
        guard let d = (IOHIDManagerCopyDevices(m) as? Set<IOHIDDevice>)?.first,
              IOHIDDeviceOpen(d, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { return nil }
        return d
    }()
    static let exists = angle() != nil

    private static func angle() -> Int? {
        guard let sensor else { return nil }
        var bytes = [UInt8](repeating: 0, count: 8), count = bytes.count
        guard IOHIDDeviceGetReport(sensor, kIOHIDReportTypeFeature, 1, &bytes, &count) == kIOReturnSuccess, count >= 3 else { return nil }
        let a = Int(bytes[2]) << 8 | Int(bytes[1])
        return 0...360 ~= a ? a : nil
    }

    private var tilt = Tilt()
    private var timer: Timer?
    private var last: Int?
    private var moved = Date.distantPast

    func start() {
        guard timer == nil, read() != nil else { return }
        look()
    }

    func stop() {
        timer?.invalidate()
        (timer, last, tilt) = (nil, nil, Tilt())
    }

    /// Four times a second, and twenty while the screen moves.
    private func look() {
        let now = Date(), angle = read()
        if let angle {
            if let last, last != angle { moved = now }
            last = angle
            if let speed = tilt.add(angle, at: now.timeIntervalSinceReferenceDate) { onTilt?(speed) }
        }
        let wait = angle == nil ? 5 : now.timeIntervalSince(moved) < 1 ? 0.05 : 0.25
        let t = Timer(timeInterval: wait, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
        t.tolerance = wait / 5
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }
}
