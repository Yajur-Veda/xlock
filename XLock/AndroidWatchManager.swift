import Foundation
@preconcurrency import CoreBluetooth
import Combine

struct DiscoveredBLEDevice: Identifiable, Equatable {
    let id: UUID
    let name: String
    var rssi: Int
    var lastSeen: Date
}

@MainActor
final class AndroidWatchManager: NSObject, ObservableObject {
    static let shared = AndroidWatchManager()

    @Published private(set) var bluetoothState: CBManagerState = .unknown
    @Published private(set) var isScanning = false
    @Published private(set) var discoveredDevices: [DiscoveredBLEDevice] = []
    @Published private(set) var lastCheckStatus: String = ""

    private var centralManager: CBCentralManager?
    private var scanStopTask: DispatchWorkItem?
    private var verifyCompletion: ((Bool, String) -> Void)?
    private var verifyTargetUUID: UUID?
    private var verifyMinRSSI: Int = -68

    private override init() {
        super.init()
    }

    private func ensureCentral() {
        if centralManager == nil {
            centralManager = CBCentralManager(delegate: self, queue: nil)
        }
    }

    var stateDescription: String {
        switch bluetoothState {
        case .poweredOn: return "Bluetooth Ready"
        case .poweredOff: return "Bluetooth is Off"
        case .unauthorized: return "Bluetooth Permission Denied"
        case .unsupported: return "Bluetooth Unsupported"
        case .resetting: return "Bluetooth Resetting..."
        default: return "Checking Bluetooth..."
        }
    }

    func startScanning(duration: TimeInterval = 12.0) {
        ensureCentral()
        discoveredDevices.removeAll()
        isScanning = true
        scanStopTask?.cancel()

        if centralManager?.state == .poweredOn {
            centralManager?.scanForPeripherals(
                withServices: nil,
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
            )
        }

        let stop = DispatchWorkItem { [weak self] in
            self?.stopScanning()
        }
        scanStopTask = stop
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: stop)
    }

    func stopScanning() {
        scanStopTask?.cancel()
        scanStopTask = nil
        centralManager?.stopScan()
        isScanning = false
    }

    /// Verifies that the paired Android/Wear OS watch is physically close to the Mac over local BLE.
    func verifyWatchProximity(
        targetUUIDString: String,
        minRSSI: Int,
        timeout: TimeInterval = 3.5,
        completion: @escaping (Bool, String) -> Void
    ) {
        guard let uuid = UUID(uuidString: targetUUIDString) else {
            completion(false, "No Android Watch paired.")
            return
        }

        ensureCentral()
        guard centralManager?.state == .poweredOn else {
            completion(false, stateDescription)
            return
        }

        verifyCompletion = completion
        verifyTargetUUID = uuid
        verifyMinRSSI = minRSSI

        centralManager?.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )

        DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
            guard let self, let pending = self.verifyCompletion else { return }
            self.verifyCompletion = nil
            self.verifyTargetUUID = nil
            self.centralManager?.stopScan()
            let msg = "Paired Android Watch not within range (≥ \(minRSSI) dBm)."
            self.lastCheckStatus = msg
            pending(false, msg)
        }
    }
}

extension AndroidWatchManager: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let state = central.state
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.bluetoothState = state
            if state == .poweredOn && self.isScanning {
                central.scanForPeripherals(
                    withServices: nil,
                    options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
                )
            }
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let id = peripheral.identifier
        let rssiVal = RSSI.intValue
        guard rssiVal < 0 && rssiVal > -127 else { return }

        let advName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = (peripheral.name ?? advName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        Task { @MainActor [weak self] in
            guard let self else { return }

            if let target = self.verifyTargetUUID, target == id, let completion = self.verifyCompletion {
                if rssiVal >= self.verifyMinRSSI {
                    self.verifyCompletion = nil
                    self.verifyTargetUUID = nil
                    central.stopScan()
                    let label = name.isEmpty ? "Android Watch" : name
                    let msg = "Verified \(label) nearby (\(rssiVal) dBm)!"
                    self.lastCheckStatus = msg
                    completion(true, msg)
                    return
                }
            }

            let displayName = name.isEmpty ? "Bluetooth Device (\(id.uuidString.prefix(6)))" : name
            if let idx = self.discoveredDevices.firstIndex(where: { $0.id == id }) {
                self.discoveredDevices[idx].rssi = rssiVal
                self.discoveredDevices[idx].lastSeen = Date()
            } else if !name.isEmpty {
                self.discoveredDevices.append(DiscoveredBLEDevice(id: id, name: displayName, rssi: rssiVal, lastSeen: Date()))
                self.discoveredDevices.sort { $0.rssi > $1.rssi }
            }
        }
    }
}
