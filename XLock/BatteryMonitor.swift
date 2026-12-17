import Foundation
import IOKit.ps

@MainActor
final class BatteryMonitor {
    static let shared = BatteryMonitor()

    private var timer: Timer?
    var onPowerStateChanged: (() -> Void)?

    private init() {}

    func startMonitoring() {
        stopMonitoring()
        timer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onPowerStateChanged?()
            }
        }
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }

    /// Returns true if the Mac is running on battery and at or below the given percentage threshold.
    func isLowBattery(thresholdPercent: Int) -> Bool {
        guard let info = currentBatteryInfo() else { return false }
        return !info.isPluggedIn && info.percentage <= thresholdPercent
    }

    func currentBatteryInfo() -> (isPluggedIn: Bool, percentage: Int)? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              !list.isEmpty else {
            return nil
        }

        for ps in list {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, ps)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            if let type = desc[kIOPSTypeKey] as? String, type == kIOPSInternalBatteryType {
                let powerState = desc[kIOPSPowerSourceStateKey] as? String
                let isPluggedIn = (powerState == kIOPSACPowerValue)
                let current = desc[kIOPSCurrentCapacityKey] as? Int ?? 100
                let maxCap = desc[kIOPSMaxCapacityKey] as? Int ?? 100
                let pct = maxCap > 0 ? Int((Double(current) / Double(maxCap)) * 100.0) : 100
                return (isPluggedIn, pct)
            }
        }
        return nil
    }
}
