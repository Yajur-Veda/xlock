import AppKit
import AVFoundation
import Combine
import CoreGraphics

@MainActor
final class LockState: ObservableObject {
    @Published var isLocked = false
    @Published private(set) var screenRecordingGranted = false
    @Published private(set) var accessibilityGranted = false
    @Published private(set) var inputMonitoringGranted = false
    @Published private(set) var cameraGranted = false

    var onToggle: (() -> Void)?

    /// Clear Glass requires only Accessibility + Input Monitoring.
    /// Screen Recording and Camera are optional.
    var allPermissionsReady: Bool {
        accessibilityGranted && inputMonitoringGranted
    }

    func toggle() { onToggle?() }

    func recheckPermissions() {
        screenRecordingGranted = CGPreflightScreenCaptureAccess()
        accessibilityGranted = InputGuard.accessibilityGranted()
        inputMonitoringGranted = InputGuard.inputMonitoringGranted()
        cameraGranted = AVCaptureDevice.authorizationStatus(for: .video) == .authorized
        if accessibilityGranted && inputMonitoringGranted {
            Preferences.shared.hasPreviouslyGrantedPermissions = true
        }
    }
}
