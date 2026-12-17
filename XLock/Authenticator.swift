import LocalAuthentication
import AppKit

final class Authenticator {
    static let shared = Authenticator()

    private var activeContext: LAContext?
    private var isEvaluating = false

    private init() {}

    private var watchOnlyPolicy: LAPolicy {
        if #available(macOS 15.0, *) {
            return .deviceOwnerAuthenticationWithCompanion
        } else {
            return .deviceOwnerAuthenticationWithWatch
        }
    }

    private var biometricsOrWatchPolicy: LAPolicy {
        if #available(macOS 15.0, *) {
            return .deviceOwnerAuthenticationWithBiometricsOrCompanion
        } else {
            return .deviceOwnerAuthenticationWithBiometricsOrWatch
        }
    }

    /// Checks if Apple Watch (Companion) unlock is currently available and paired in macOS.
    func isWatchAvailable() -> (available: Bool, reason: String) {
        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(watchOnlyPolicy, error: &error) {
            return (true, "Apple Watch ready")
        }
        let desc = error?.localizedDescription ?? "Enable 'Use Apple Watch to unlock your Mac' in System Settings → Touch ID & Password."
        return (false, desc)
    }

    /// Checks if device owner authentication (Touch ID, Apple Watch, or device password) is configured and available.
    func isAuthenticationAvailable() -> Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(biometricsOrWatchPolicy, error: &error) ||
               context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    /// Evaluates Touch ID, Apple Watch, or system password (used by the Unlock Shortcut ⌘⇧U).
    func evaluateUnlock(reason: String, completion: @escaping (Bool, Error?) -> Void) {
        guard !isEvaluating else { return }
        isEvaluating = true

        activeContext?.invalidate()
        let context = LAContext()
        activeContext = context

        var error: NSError?
        let policy: LAPolicy
        if context.canEvaluatePolicy(biometricsOrWatchPolicy, error: &error) {
            policy = biometricsOrWatchPolicy
        } else if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            policy = .deviceOwnerAuthentication
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.isEvaluating = false
                completion(false, error)
            }
            return
        }

        context.evaluatePolicy(policy, localizedReason: reason) { success, evalError in
            DispatchQueue.main.async { [weak self] in
                self?.isEvaluating = false
                if self?.activeContext === context {
                    self?.activeContext = nil
                }
                completion(success, evalError)
            }
        }
    }

    /// Evaluates Apple Watch ONLY (never Touch ID or password), used by Tap-to-Unlock.
    func evaluateWatchOnlyUnlock(reason: String, completion: @escaping (Bool, Error?) -> Void) {
        guard !isEvaluating else { return }

        activeContext?.invalidate()
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(watchOnlyPolicy, error: &error) else {
            DispatchQueue.main.async {
                completion(false, error)
            }
            return
        }

        isEvaluating = true
        activeContext = context

        context.evaluatePolicy(watchOnlyPolicy, localizedReason: reason) { success, evalError in
            DispatchQueue.main.async { [weak self] in
                self?.isEvaluating = false
                if self?.activeContext === context {
                    self?.activeContext = nil
                }
                completion(success, evalError)
            }
        }
    }

    /// Sends a Watch-only test request directly to the user's paired Apple Watch.
    func testWatchAuthentication(completion: @escaping (Bool, String) -> Void) {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(watchOnlyPolicy, error: &error) else {
            let msg = error?.localizedDescription ?? "Apple Watch unlock is not available. Enable it in System Settings → Touch ID & Password and ensure your watch is unlocked on your wrist."
            completion(false, msg)
            return
        }

        let hostName = Host.current().localizedName ?? "your Mac"
        context.evaluatePolicy(
            watchOnlyPolicy,
            localizedReason: "approve X Lock test on \(hostName)"
        ) { success, evalError in
            DispatchQueue.main.async {
                if success {
                    completion(true, "Apple Watch approval succeeded!")
                } else {
                    let msg = evalError?.localizedDescription ?? "Apple Watch approval failed or canceled."
                    completion(false, msg)
                }
            }
        }
    }

    /// Sends a test prompt for Touch ID / Password.
    func testAuthentication(completion: @escaping (Bool, String) -> Void) {
        let context = LAContext()
        var error: NSError?
        let policy: LAPolicy = context.canEvaluatePolicy(biometricsOrWatchPolicy, error: &error)
            ? biometricsOrWatchPolicy
            : .deviceOwnerAuthentication

        guard context.canEvaluatePolicy(policy, error: &error) else {
            completion(false, error?.localizedDescription ?? "Authentication unavailable.")
            return
        }

        context.evaluatePolicy(
            policy,
            localizedReason: "test Touch ID and Apple Watch authentication for X Lock"
        ) { success, evalError in
            DispatchQueue.main.async {
                if success {
                    completion(true, "Authentication succeeded!")
                } else {
                    let msg = evalError?.localizedDescription ?? "Authentication failed or canceled."
                    completion(false, msg)
                }
            }
        }
    }
}
