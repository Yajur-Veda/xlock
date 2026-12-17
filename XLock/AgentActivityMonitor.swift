import AppKit
import Darwin
import UserNotifications

@MainActor
final class AgentActivityMonitor {
    static let shared = AgentActivityMonitor()

    struct WatchTarget {
        let processToken: String
        let displayName: String
    }

    private let targets: [WatchTarget] = [
        WatchTarget(processToken: "claude", displayName: "Claude Code"),
        WatchTarget(processToken: "codex", displayName: "Codex"),
        WatchTarget(processToken: "cursor", displayName: "Cursor"),
        WatchTarget(processToken: "windsurf", displayName: "Windsurf"),
        WatchTarget(processToken: "xcodebuild", displayName: "xcodebuild"),
        WatchTarget(processToken: "cargo", displayName: "Cargo Build"),
        WatchTarget(processToken: "pytest", displayName: "pytest"),
        WatchTarget(processToken: "docker", displayName: "Docker")
    ]

    private var timer: Timer?
    private var activeSince: Date?
    private var lastDetectedName: String?
    private var didNotifyFinish = false

    var onStatusUpdate: ((String) -> Void)?
    var onAgentFinished: ((String) -> Void)?

    private init() {}

    func startMonitoring() {
        stopMonitoring()
        activeSince = nil
        lastDetectedName = nil
        didNotifyFinish = false

        poll()
        timer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.poll()
            }
        }
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
        activeSince = nil
        lastDetectedName = nil
        didNotifyFinish = false
    }

    private func poll() {
        let runningNames = currentProcessNames()
        let detected = targets.first { target in
            runningNames.contains { $0.contains(target.processToken) }
        }

        if let active = detected {
            if activeSince == nil {
                activeSince = Date()
            }
            lastDetectedName = active.displayName
            didNotifyFinish = false
            let elapsed = Int(Date().timeIntervalSince(activeSince ?? Date()))
            let mins = elapsed / 60
            let secs = elapsed % 60
            let formatted = String(format: "%02d:%02d", mins, secs)
            onStatusUpdate?("● \(active.displayName) · \(formatted)")
        } else if let finishedName = lastDetectedName {
            onStatusUpdate?("✓ \(finishedName) finished")
            if !didNotifyFinish {
                didNotifyFinish = true
                onAgentFinished?(finishedName)
            }
        } else {
            onStatusUpdate?("Monitoring agents & builds…")
        }
    }

    func sendFinishNotification(agentName: String) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "X Lock — \(agentName) Finished"
            content.body = "Your background task completed while your Mac was locked."
            content.sound = .default
            let req = UNNotificationRequest(
                identifier: "xlock.agent.finish.\(UUID().uuidString)",
                content: content,
                trigger: nil
            )
            center.add(req)
        }
    }

    private func currentProcessNames() -> [String] {
        var names: [String] = []
        for app in NSWorkspace.shared.runningApplications {
            if let name = app.localizedName?.lowercased() {
                names.append(name)
            }
        }

        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0]
        var size: size_t = 0
        guard sysctl(&mib, 4, nil, &size, nil, 0) == 0, size > 0 else {
            return names
        }

        let count = size / MemoryLayout<kinfo_proc>.stride
        var procs = [kinfo_proc](repeating: kinfo_proc(), count: count)
        guard sysctl(&mib, 4, &procs, &size, nil, 0) == 0 else {
            return names
        }

        let actualCount = size / MemoryLayout<kinfo_proc>.stride
        for i in 0..<actualCount {
            var comm = procs[i].kp_proc.p_comm
            let str = withUnsafePointer(to: &comm) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXCOMLEN)) {
                    String(cString: $0)
                }
            }
            if !str.isEmpty {
                names.append(str.lowercased())
            }
        }
        return names
    }
}
