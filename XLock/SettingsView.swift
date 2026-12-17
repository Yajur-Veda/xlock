import SwiftUI
import LocalAuthentication
import UniformTypeIdentifiers

enum SettingsTab: String, CaseIterable, Identifiable {
    case overview
    case lockAndUnlock
    case automation
    case displays
    case reactions
    case intruderPhoto
    case appearance
    case permissions
    case privacy
    case advanced

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .lockAndUnlock: return "Lock & Unlock"
        case .automation: return "Automation"
        case .displays: return "Displays & Glass"
        case .reactions: return "Intruder Reactions"
        case .intruderPhoto: return "Intruder Photo"
        case .appearance: return "Appearance"
        case .permissions: return "Permissions"
        case .privacy: return "Privacy & Security"
        case .advanced: return "Advanced"
        }
    }

    var icon: String {
        switch self {
        case .overview: return "info.circle"
        case .lockAndUnlock: return "lock.shield"
        case .automation: return "bolt.circle"
        case .displays: return "display.2"
        case .reactions: return "sparkles"
        case .intruderPhoto: return "camera.viewfinder"
        case .appearance: return "paintpalette"
        case .permissions: return "hand.raised"
        case .privacy: return "checkmark.shield"
        case .advanced: return "gearshape.2"
        }
    }
}

extension Notification.Name {
    static let xlockSelectSettingsTab = Notification.Name("xlockSelectSettingsTab")
}

struct SettingsView: View {
    @EnvironmentObject var lockState: LockState
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var photoManager: IntruderPhotoManager
    @EnvironmentObject var auditLog: SecurityAuditLog
    @EnvironmentObject var androidWatchManager: AndroidWatchManager

    @State private var selectedTab: SettingsTab

    init(initialTab: SettingsTab = .overview) {
        _selectedTab = State(initialValue: initialTab)
    }

    var body: some View {
        NavigationSplitView {
            List(SettingsTab.allCases, selection: $selectedTab) { tab in
                Label(tab.title, systemImage: tab.icon)
                    .tag(tab)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 175, ideal: 190, max: 210)
        } detail: {
            Group {
                switch selectedTab {
                case .overview:
                    OverviewTab()
                case .lockAndUnlock:
                    LockAndUnlockTab()
                case .automation:
                    AutomationTab()
                case .displays:
                    DisplaysTab()
                case .reactions:
                    ReactionsTab()
                case .intruderPhoto:
                    IntruderPhotoTab()
                case .appearance:
                    AppearanceTab()
                case .permissions:
                    PermissionsTab()
                case .privacy:
                    PrivacyTab()
                case .advanced:
                    AdvancedTab()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 660, minHeight: 520)
        .tint(preferences.appAccent.color)
        .preferredColorScheme(preferences.appTheme.colorScheme)
        .onAppear { lockState.recheckPermissions() }
        .onReceive(NotificationCenter.default.publisher(for: .xlockSelectSettingsTab)) { note in
            if let tab = note.object as? SettingsTab {
                selectedTab = tab
            }
        }
    }
}

// MARK: - Overview Tab

private struct OverviewTab: View {
    @EnvironmentObject var lockState: LockState
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var photoManager: IntruderPhotoManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 16) {
                    Image(systemName: "lock.rectangle.on.rectangle.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(preferences.appAccent.color)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("XLock")
                            .font(.title2.bold())
                        Text("Watch your AI work. Touch nothing.")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(lockState.isLocked ? "Deactivate Lock" : "Activate Lock") {
                        lockState.toggle()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(lockState.isLocked ? .red : preferences.appAccent.color)
                }

                Divider()

                HStack(spacing: 10) {
                    StatusBadge(label: "Lock", active: lockState.isLocked,
                                activeText: "Active", inactiveText: "Inactive")
                    StatusBadge(label: "Permissions", active: lockState.allPermissionsReady,
                                activeText: "Ready", inactiveText: "Missing")
                    StatusBadge(label: "Glass", active: true,
                                activeText: preferences.wardLook.title, inactiveText: "")
                    StatusBadge(label: "Keep Awake", active: preferences.keepMacAwake,
                                activeText: "On", inactiveText: "Off")
                }

                if !photoManager.photos.isEmpty {
                    HStack(spacing: 12) {
                        Image(systemName: "camera.viewfinder")
                            .font(.title3)
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(photoManager.photos.count) Intruder Photo\(photoManager.photos.count == 1 ? "" : "s") Captured")
                                .font(.subheadline.bold())
                            Text("View who tried to unlock your Mac directly inside XLock.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("View Photos") {
                            NotificationCenter.default.post(name: .xlockSelectSettingsTab, object: SettingsTab.intruderPhoto)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(12)
                    .background(Color.orange.opacity(0.12))
                    .cornerRadius(12)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Ward Look")
                        .font(.headline)

                    Picker("", selection: $preferences.wardLook) {
                        ForEach(WardLook.allCases) { look in
                            Text(look.title).tag(look)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(preferences.wardLook.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 12) {
                    Text("How XLock Works")
                        .font(.headline)

                    StepRow(
                        number: "1",
                        title: "Lock Your Mac (\(preferences.activateHotkey.displayString))",
                        desc: "Press your global shortcut or use the menu bar icon. Input is immediately hard-locked at the event-tap level."
                    )
                    StepRow(
                        number: "2",
                        title: "Step Away & Botsit Agents",
                        desc: "Your desktop remains 100% visible behind Clear Glass (or Live Glass). Claude Code, Cursor, Codex, or long builds continue uninterrupted."
                    )
                    StepRow(
                        number: "3",
                        title: "Unlock Instantly (\(preferences.unlockHotkey.displayString))",
                        desc: "Return to your desk and rest your finger on Touch ID or double-press your Apple Watch."
                    )
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                HStack {
                    Text("Install via Homebrew: ")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("brew install --cask shubhransh-gupta/tap/xlock")
                        .font(.caption.monospaced())
                        .foregroundStyle(.primary)
                }
            }
            .padding(22)
        }
    }
}

// MARK: - Lock & Unlock Tab

private struct LockAndUnlockTab: View {
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var androidWatchManager: AndroidWatchManager
    @State private var testAuthResult: String?
    @State private var isTesting = false
    @State private var androidTestResult: String?
    @State private var isTestingAndroid = false
    @State private var watchStatus = Authenticator.shared.isWatchAvailable()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Apple Watch & Touch ID Unlock")
                        .font(.headline)

                    Text("XLock uses macOS LocalAuthentication to allow seamless unlock via Touch ID, Apple Watch, or your system password.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Toggle("Tap to unlock with Apple Watch", isOn: $preferences.appleWatchTapUnlock)
                        .font(.subheadline)
                    Text("When enabled, touching the keyboard or trackpad while locked sends a watch approval request (rate-limited to every 5s).")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 20)

                    Toggle("Tap to unlock with Android Watch", isOn: $preferences.androidWatchTapUnlock)
                        .font(.subheadline)
                    Text("When enabled, touching the keyboard or trackpad while locked checks local Bluetooth proximity to your paired Android / Wear OS watch.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 20)

                    if preferences.androidWatchTapUnlock {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(preferences.pairedAndroidWatchUUID.isEmpty
                                     ? "No Android Watch paired"
                                     : "Paired: \(preferences.pairedAndroidWatchName)")
                                    .font(.caption.bold())
                                    .foregroundStyle(preferences.pairedAndroidWatchUUID.isEmpty ? .orange : .green)
                                Spacer()
                                if !preferences.pairedAndroidWatchUUID.isEmpty {
                                    Button("Unpair") {
                                        preferences.pairedAndroidWatchUUID = ""
                                        preferences.pairedAndroidWatchName = ""
                                        androidTestResult = nil
                                    }
                                    .font(.caption)
                                }
                                Button(androidWatchManager.isScanning ? "Stop Scan" : "Scan for Watch") {
                                    if androidWatchManager.isScanning {
                                        androidWatchManager.stopScanning()
                                    } else {
                                        androidWatchManager.startScanning()
                                    }
                                }
                                .font(.caption)
                            }

                            if !preferences.pairedAndroidWatchUUID.isEmpty {
                                HStack {
                                    Text("Unlock range: \(preferences.androidWatchRSSIThreshold) dBm")
                                        .font(.caption2)
                                    Slider(
                                        value: Binding(
                                            get: { Double(preferences.androidWatchRSSIThreshold) },
                                            set: { preferences.androidWatchRSSIThreshold = Int($0) }
                                        ),
                                        in: -85 ... -45,
                                        step: 1
                                    )
                                    .frame(width: 150)

                                    Button(isTestingAndroid ? "Checking…" : "Test Android Watch") {
                                        isTestingAndroid = true
                                        androidTestResult = nil
                                        androidWatchManager.verifyWatchProximity(
                                            targetUUIDString: preferences.pairedAndroidWatchUUID,
                                            minRSSI: preferences.androidWatchRSSIThreshold
                                        ) { _, msg in
                                            isTestingAndroid = false
                                            androidTestResult = msg
                                        }
                                    }
                                    .font(.caption)
                                    .disabled(isTestingAndroid)
                                }
                            }

                            if let androidTestResult {
                                Text(androidTestResult)
                                    .font(.caption2)
                                    .foregroundStyle(androidTestResult.contains("Verified") ? .green : .orange)
                            }

                            if androidWatchManager.isScanning || !androidWatchManager.discoveredDevices.isEmpty {
                                Text(androidWatchManager.discoveredDevices.isEmpty
                                     ? "Scanning nearby Bluetooth devices… (\(androidWatchManager.stateDescription))"
                                     : "Select your Wear OS Watch:")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)

                                ForEach(androidWatchManager.discoveredDevices.prefix(6)) { dev in
                                    HStack {
                                        Text(dev.name)
                                            .font(.caption)
                                        Spacer()
                                        Text("\(dev.rssi) dBm")
                                            .font(.caption2.monospaced())
                                            .foregroundStyle(.secondary)
                                        Button("Pair") {
                                            preferences.pairedAndroidWatchUUID = dev.id.uuidString
                                            preferences.pairedAndroidWatchName = dev.name
                                            androidWatchManager.stopScanning()
                                        }
                                        .font(.caption2)
                                    }
                                }
                            }
                        }
                        .padding(10)
                        .background(Color.secondary.opacity(0.08))
                        .cornerRadius(8)
                        .padding(.leading, 16)
                    }

                    HStack(spacing: 8) {
                        Circle()
                            .fill(watchStatus.available ? Color.green : Color.orange)
                            .frame(width: 8, height: 8)
                        Text(watchStatus.available ? "Apple Watch detected & ready" : watchStatus.reason)
                            .font(.caption)
                            .foregroundStyle(watchStatus.available ? .green : .orange)
                        Spacer()
                        Button("Recheck") {
                            watchStatus = Authenticator.shared.isWatchAvailable()
                        }
                        .font(.caption)
                    }
                    .padding(8)
                    .background(Color.secondary.opacity(0.08))
                    .cornerRadius(8)

                    HStack {
                        Button(isTesting ? "Waiting for Watch..." : "Send Test to Apple Watch") {
                            isTesting = true
                            testAuthResult = nil
                            Authenticator.shared.testWatchAuthentication { _, message in
                                isTesting = false
                                testAuthResult = message
                                watchStatus = Authenticator.shared.isWatchAvailable()
                            }
                        }
                        .disabled(isTesting)

                        Button("Test Touch ID") {
                            isTesting = true
                            testAuthResult = nil
                            Authenticator.shared.testAuthentication { _, message in
                                isTesting = false
                                testAuthResult = message
                            }
                        }
                        .disabled(isTesting)

                        if let result = testAuthResult {
                            Text(result)
                                .font(.caption)
                                .foregroundStyle(result.contains("succeeded") ? .green : .orange)
                        }
                    }
                    .padding(.top, 4)

                    Text("To use Apple Watch unlock, ensure 'Use Apple Watch to unlock your Mac and apps' is enabled in System Settings → Touch ID & Password.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Keyboard Shortcuts")
                        .font(.headline)

                    HStack {
                        Text("Activate Lock Shortcut")
                        Spacer()
                        Picker("", selection: $preferences.activateHotkey) {
                            Text("⌘⇧M (Default)").tag(HotkeyCombo.activate)
                            Text("⌘⇧L (Wardlume style)").tag(HotkeyCombo.activateWardlume)
                            Text("⌘⌥L").tag(HotkeyCombo.activateOption)
                        }
                        .frame(width: 210)
                    }

                    HStack {
                        Text("Unlock Shortcut")
                        Spacer()
                        Picker("", selection: $preferences.unlockHotkey) {
                            Text("⌘⇧U (Default)").tag(HotkeyCombo.unlock)
                        }
                        .frame(width: 210)
                    }

                    Divider()

                    Toggle("Enable Emergency Exit Shortcut", isOn: $preferences.emergencyExitEnabled)
                        .font(.subheadline.bold())

                    if preferences.emergencyExitEnabled {
                        HStack {
                            Text("Emergency Exit Shortcut")
                            Spacer()
                            Picker("", selection: $preferences.emergencyExitHotkey) {
                                Text("⌃⌥⌘Esc (Default)").tag(HotkeyCombo.emergencyExitDefault)
                                Text("⌃⇧⌘E").tag(HotkeyCombo.emergencyExitShiftE)
                            }
                            .frame(width: 210)
                        }
                        Text("⚠️ Warning: Anyone at the keyboard can press this shortcut to unlock without authentication. Only enable if you want a guaranteed manual escape.")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    } else {
                        Text("Disabled by default for maximum security. You can always use Touch ID, Apple Watch, Password, or macOS Force Quit (⌘⌥Esc).")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Custom Lock Banner & CLI")
                        .font(.headline)

                    TextField("Sticky note shown on lock screen (optional)", text: $preferences.customLockBanner)
                        .textFieldStyle(.roundedBorder)

                    Text("Trigger from terminal or AI agent hooks via URL scheme:")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    Text("open \"xlock://lock?message=Claude%20Code%20running\"")
                        .font(.caption.monospaced())
                        .padding(6)
                        .background(Color.black.opacity(0.12))
                        .cornerRadius(6)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)
            }
            .padding(22)
        }
    }
}

// MARK: - Automation Tab

private struct AutomationTab: View {
    @EnvironmentObject var preferences: Preferences

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Startup & Power")
                        .font(.headline)

                    Toggle("Launch XLock at Login", isOn: $preferences.launchAtLogin)
                    Text("Starts quietly in your menu bar when you log in.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 20)

                    Divider()

                    Toggle("Keep Mac Awake While Locked", isOn: $preferences.keepMacAwake)
                    Text("Prevents display and system sleep while XLock is active so AI coding agents, downloads, and builds never pause.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 20)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Auto-Lock When Idle")
                        .font(.headline)

                    HStack {
                        Text("Automatically lock after inactivity:")
                        Spacer()
                        Picker("", selection: $preferences.autoLockIdleMinutes) {
                            Text("Off").tag(0)
                            Text("1 minute").tag(1)
                            Text("3 minutes").tag(3)
                            Text("5 minutes").tag(5)
                            Text("10 minutes").tag(10)
                            Text("15 minutes").tag(15)
                            Text("30 minutes").tag(30)
                        }
                        .frame(width: 150)
                    }

                    Text("Before locking automatically, XLock shows a 10-second cancelable countdown on screen. Never triggers during active video or presentations.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 12) {
                    Text("AI Agent Status HUD")
                        .font(.headline)

                    Toggle("Show live AI agent & build status on lock screen", isOn: $preferences.showAgentStatusHUD)
                    Toggle("Notify when running agent or build finishes", isOn: $preferences.notifyOnAgentFinish)
                    Toggle("Allow Mac to sleep after agent finishes", isOn: $preferences.allowSleepAfterAgentFinish)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)
            }
            .padding(22)
        }
    }
}

// MARK: - Displays & Glass Tab

private struct DisplaysTab: View {
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var lockState: LockState
    @State private var newMaskedApp = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Glass Mode")
                        .font(.headline)

                    Picker("Default Ward Look", selection: $preferences.wardLook) {
                        ForEach(WardLook.allCases) { look in
                            Text(look.title).tag(look)
                        }
                    }

                    Text(preferences.wardLook.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if preferences.wardLook == .liveGlass && !lockState.screenRecordingGranted {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text("Screen Recording permission is not granted. XLock will use Clear Glass until granted.")
                                .font(.caption)
                            Spacer()
                            Button("Grant") {
                                PermissionHelper.requestScreenRecording()
                                lockState.recheckPermissions()
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    Divider()

                    Toggle("Switch to Clear Glass on low battery", isOn: $preferences.clearGlassOnLowBattery)
                    if preferences.clearGlassOnLowBattery {
                        HStack {
                            Text("Battery threshold: \(preferences.lowBatteryThreshold)%")
                                .font(.caption)
                            Spacer()
                            Slider(
                                value: Binding(
                                    get: { Double(preferences.lowBatteryThreshold) },
                                    set: { preferences.lowBatteryThreshold = Int($0) }
                                ),
                                in: 10...25,
                                step: 1
                            )
                            .frame(width: 180)
                        }
                        Text("Automatically switches Live Glass to Clear Glass when unplugged at or below this battery level, and restores it when plugged in.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Multi-Monitor Protection")
                        .font(.headline)

                    Picker("Other Monitors", selection: $preferences.secondaryDisplayMode) {
                        ForEach(SecondaryDisplayMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }

                    Text("Unplugging or plugging an external monitor while locked never unlocks your Mac — the lock automatically adapts to remaining displays.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Safe Scroll & Privacy-Masked Apps")
                        .font(.headline)

                    Toggle("Safe Scroll (allow scroll wheel while locked)", isOn: $preferences.safeScrollEnabled)
                    Text("Let teammates or yourself scroll terminal logs without unlocking. All clicks and keystrokes stay blocked.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 20)

                    Divider()

                    Toggle("Blur Privacy-Masked Apps while locked", isOn: $preferences.privacyMaskEnabled)
                    if preferences.privacyMaskEnabled {
                        Text("Visible windows for these apps are automatically blurred while your IDE/Terminal stays clear:")
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        HStack {
                            TextField("App name (e.g. Notes, WhatsApp)", text: $newMaskedApp)
                                .textFieldStyle(.roundedBorder)
                            Button("Add") {
                                let trimmed = newMaskedApp.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !trimmed.isEmpty && !preferences.privacyMaskedApps.contains(trimmed) {
                                    preferences.privacyMaskedApps.append(trimmed)
                                }
                                newMaskedApp = ""
                            }
                        }

                        FlowTagsView(items: preferences.privacyMaskedApps) { item in
                            preferences.privacyMaskedApps.removeAll { $0 == item }
                        }
                    }
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Built-in Safety & Escapes")
                        .font(.headline)

                    Label("Force Quit (⌘⌥Esc) is reserved by macOS and always unlocks.", systemImage: "checkmark.shield")
                        .font(.caption)
                    Label("Closing the lid or system sleep automatically ends the lock.", systemImage: "moon.zzz")
                        .font(.caption)
                    Label("Trackpad gestures (Mission Control, Spaces, Launchpad) and media keys are blocked.", systemImage: "hand.raised.slash")
                        .font(.caption)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)
            }
            .padding(22)
        }
    }
}

// MARK: - Intruder Reactions Tab

private struct ReactionsTab: View {
    @EnvironmentObject var preferences: Preferences

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Reaction Pack")
                        .font(.headline)

                    Picker("When someone touches your Mac:", selection: $preferences.reactionPack) {
                        ForEach(ReactionPack.allCases) { pack in
                            Text(pack.title).tag(pack)
                        }
                    }

                    Text(preferences.reactionPack.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack {
                        Text("Reaction Cooldown")
                        Spacer()
                        Picker("", selection: $preferences.reactionCooldownSeconds) {
                            Text("2 seconds").tag(2.0)
                            Text("3 seconds (Default)").tag(3.0)
                            Text("5 seconds").tag(5.0)
                            Text("10 seconds").tag(10.0)
                        }
                        .frame(width: 180)
                    }
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                if preferences.reactionPack == .custom {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Custom Image & Sound")
                            .font(.headline)

                        HStack {
                            Text("Image:")
                            Text(preferences.customReactionImagePath.isEmpty
                                 ? "None selected"
                                 : URL(fileURLWithPath: preferences.customReactionImagePath).lastPathComponent)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            Button("Choose Image…") {
                                pickFile(types: [.image]) { path in
                                    preferences.customReactionImagePath = path
                                }
                            }
                            if !preferences.customReactionImagePath.isEmpty {
                                Button("Clear") { preferences.customReactionImagePath = "" }
                            }
                        }

                        HStack {
                            Text("Sound:")
                            Text(preferences.customReactionSoundPath.isEmpty
                                 ? "Default alert sound"
                                 : URL(fileURLWithPath: preferences.customReactionSoundPath).lastPathComponent)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            Button("Choose Sound…") {
                                pickFile(types: [.audio]) { path in
                                    preferences.customReactionSoundPath = path
                                }
                            }
                            if !preferences.customReactionSoundPath.isEmpty {
                                Button("Clear") { preferences.customReactionSoundPath = "" }
                            }
                        }
                    }
                    .padding(14)
                    .background(Color.secondary.opacity(0.08))
                    .cornerRadius(12)
                }
            }
            .padding(22)
        }
    }

    private func pickFile(types: [UTType], onSelect: @escaping (String) -> Void) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = types
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            onSelect(url.path)
        }
    }
}

// MARK: - Intruder Photo Tab

private struct IntruderPhotoTab: View {
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var lockState: LockState
    @EnvironmentObject var photoManager: IntruderPhotoManager

    @State private var testPhotoStatus: String?
    @State private var selectedPhotoURL: URL?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Intruder Photo")
                        .font(.headline)

                    Toggle(
                        "Photograph failed unlock attempts",
                        isOn: Binding(
                            get: { preferences.intruderPhotoEnabled },
                            set: { newValue in
                                if newValue {
                                    photoManager.requestCameraPermission { granted in
                                        lockState.recheckPermissions()
                                        if granted {
                                            preferences.intruderPhotoEnabled = true
                                        }
                                    }
                                } else {
                                    preferences.intruderPhotoEnabled = false
                                }
                            }
                        )
                    )
                    .disabled(lockState.isLocked)

                    Text("When someone fails Touch ID or password while locked, XLock captures one photo with your Mac's camera. Cancelling never triggers it. Photos stay locally on your Mac.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Toggle("Show \"Failed unlocks are photographed\" on lock screen", isOn: $preferences.showIntruderPhotoNotice)
                        .disabled(!preferences.intruderPhotoEnabled)

                    HStack {
                        Text("Auto-delete photos after:")
                        Spacer()
                        Picker("", selection: $preferences.intruderPhotoRetentionDays) {
                            Text("7 days").tag(7)
                            Text("30 days").tag(30)
                            Text("90 days").tag(90)
                            Text("Never").tag(0)
                        }
                        .frame(width: 140)
                    }

                    HStack {
                        Button(photoManager.isCapturing ? "Capturing…" : "Take Test Photo") {
                            testPhotoStatus = nil
                            photoManager.requestCameraPermission { granted in
                                lockState.recheckPermissions()
                                guard granted else {
                                    testPhotoStatus = "Camera permission required."
                                    return
                                }
                                photoManager.capturePhoto { url in
                                    testPhotoStatus = url != nil ? "Test photo saved." : "Capture failed."
                                }
                            }
                        }
                        .disabled(photoManager.isCapturing)

                        if let status = testPhotoStatus {
                            Text(status)
                                .font(.caption)
                                .foregroundStyle(status.contains("saved") ? .green : .orange)
                        }
                    }
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Captured Photos (\(photoManager.photos.count))")
                            .font(.headline)
                        Spacer()
                        Button("Open in Finder") { photoManager.openInFinder() }
                        Button("Export…") { exportPhotos() }
                            .disabled(photoManager.photos.isEmpty)
                        Button("Delete All", role: .destructive) { photoManager.deleteAllPhotos() }
                            .disabled(photoManager.photos.isEmpty)
                    }

                    if photoManager.photos.isEmpty {
                        Text("No intruder photos captured.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 12)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 12)], spacing: 12) {
                            ForEach(photoManager.photos, id: \.self) { url in
                                Button {
                                    selectedPhotoURL = url
                                } label: {
                                    VStack(spacing: 5) {
                                        if let img = NSImage(contentsOf: url) {
                                            Image(nsImage: img)
                                                .resizable()
                                                .aspectRatio(contentMode: .fill)
                                                .frame(width: 130, height: 92)
                                                .clipped()
                                                .cornerRadius(8)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 8)
                                                        .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                                                )
                                        }
                                        Text(photoManager.formattedTimestamp(for: url))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)
            }
            .padding(22)
        }
        .onAppear { photoManager.reloadPhotos() }
        .sheet(item: Binding(
            get: { selectedPhotoURL.map { SelectedPhotoItem(url: $0) } },
            set: { selectedPhotoURL = $0?.url }
        )) { item in
            IntruderPhotoLightboxView(
                photoURL: item.url,
                photos: photoManager.photos,
                formattedTime: photoManager.formattedTimestamp(for: item.url),
                onSelect: { selectedPhotoURL = $0 },
                onDelete: {
                    let current = item.url
                    selectedPhotoURL = nil
                    photoManager.deletePhoto(at: current)
                },
                onClose: { selectedPhotoURL = nil }
            )
        }
    }

    private func exportPhotos() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Export Here"
        if panel.runModal() == .OK, let dir = panel.url {
            _ = photoManager.exportPhotos(to: dir)
        }
    }
}

// MARK: - Appearance Tab

private struct AppearanceTab: View {
    @EnvironmentObject var preferences: Preferences

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Theme")
                        .font(.headline)

                    Picker("Settings Appearance", selection: $preferences.appTheme) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(theme.title).tag(theme)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text("Applies to XLock Settings and prompts. The lock glass itself always stays dark for high contrast.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Accent Color")
                        .font(.headline)

                    HStack(spacing: 14) {
                        ForEach(AppAccent.allCases) { accent in
                            Button {
                                preferences.appAccent = accent
                            } label: {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(accent.color)
                                        .frame(width: 12, height: 12)
                                    Text(accent.title)
                                        .font(.subheadline)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(preferences.appAccent == accent ? accent.color : Color.secondary.opacity(0.3), lineWidth: 1.5)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)
            }
            .padding(22)
        }
    }
}

// MARK: - Permissions Tab

private struct PermissionsTab: View {
    @EnvironmentObject var lockState: LockState
    @EnvironmentObject var preferences: Preferences
    @State private var copiedReset = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Required Permissions")
                    .font(.headline)
                Text("Clear Glass only requires Accessibility and Input Monitoring. Screen Recording and Camera are optional.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if !lockState.allPermissionsReady && preferences.hasPreviouslyGrantedPermissions {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Seeing XLock already enabled in System Settings after an update?", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.bold())
                            .foregroundStyle(.orange)
                        Text("macOS invalidates ad-hoc signatures across app updates even while the toggle stays ON. Toggle XLock OFF then ON in System Settings, or run the reset command:")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        HStack {
                            Text("tccutil reset All com.shubhranshgupta.xlock")
                                .font(.caption2.monospaced())
                                .padding(6)
                                .background(Color.black.opacity(0.12))
                                .cornerRadius(6)
                            Button(copiedReset ? "Copied!" : "Copy") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString("tccutil reset All com.shubhranshgupta.xlock", forType: .string)
                                copiedReset = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copiedReset = false }
                            }
                            .font(.caption2)
                        }
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.12))
                    .cornerRadius(10)
                }

                PermissionRow(
                    title: "Accessibility",
                    detail: "Required to intercept and block keyboard, mouse, and trackpad events.",
                    granted: lockState.accessibilityGranted,
                    actionTitle: "Open Accessibility",
                    action: {
                        InputGuard.requestPermissions()
                        PermissionHelper.openAccessibilitySettings()
                    }
                )

                PermissionRow(
                    title: "Input Monitoring",
                    detail: "Required for the low-level global event tap.",
                    granted: lockState.inputMonitoringGranted,
                    actionTitle: "Open Input Monitoring",
                    action: {
                        InputGuard.requestPermissions()
                        PermissionHelper.openInputMonitoringSettings()
                    }
                )

                Divider().padding(.vertical, 4)

                Text("Optional Permissions")
                    .font(.headline)

                PermissionRow(
                    title: "Screen Recording (Live Glass only)",
                    detail: "Only needed if you switch from Clear Glass to Live Glass.",
                    granted: lockState.screenRecordingGranted,
                    actionTitle: "Open Screen Recording",
                    action: {
                        PermissionHelper.requestScreenRecording()
                        PermissionHelper.openScreenRecordingSettings()
                    }
                )

                PermissionRow(
                    title: "Camera (Intruder Photo only)",
                    detail: "Only needed if you enable Intruder Photo for failed unlocks.",
                    granted: lockState.cameraGranted,
                    actionTitle: "Request Camera",
                    action: {
                        IntruderPhotoManager.shared.requestCameraPermission { _ in
                            lockState.recheckPermissions()
                        }
                    }
                )

                HStack {
                    Spacer()
                    Button("Refresh Status") {
                        lockState.recheckPermissions()
                    }
                }
            }
            .padding(22)
        }
    }
}

// MARK: - Privacy & Security Tab

private struct PrivacyTab: View {
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var auditLog: SecurityAuditLog
    @State private var copied = false
    private let verifyCommand = "codesign -d --entitlements :- /Applications/XLock.app"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Private by Design")
                        .font(.headline)

                    Label("Internet access: Blocked by macOS App Sandbox (no network entitlement).", systemImage: "network.slash")
                        .font(.subheadline)
                    Label("Screen capture: Only active in Live Glass mode while locked; nothing is ever saved.", systemImage: "eye.slash")
                        .font(.subheadline)
                    Label("Intruder photos: Stored locally in your Application Support folder only.", systemImage: "lock.doc")
                        .font(.subheadline)
                    Label("No accounts, no telemetry, no analytics, 100% open-source MIT.", systemImage: "checkmark.seal")
                        .font(.subheadline)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Verify Entitlements Yourself")
                        .font(.headline)
                    Text("Run this command in Terminal to confirm XLock has zero network entitlements:")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack {
                        Text(verifyCommand)
                            .font(.caption.monospaced())
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.black.opacity(0.12))
                            .cornerRadius(8)

                        Button(copied ? "Copied!" : "Copy") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(verifyCommand, forType: .string)
                            copied = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                copied = false
                            }
                        }
                    }
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Tamper-Proof Power Alert")
                        .font(.headline)

                    Toggle("Sound alarm if charger is unplugged while locked", isOn: $preferences.powerUnplugAlertEnabled)
                    Text("Triggers an alert sound, red border flash, and intruder photo (if enabled) when power is disconnected.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 20)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Local Session Audit Log (\(auditLog.events.count))")
                            .font(.headline)
                        Spacer()
                        Button("Clear Log") { auditLog.clear() }
                            .disabled(auditLog.events.isEmpty)
                    }

                    if auditLog.events.isEmpty {
                        Text("No security events recorded yet.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(auditLog.events.prefix(15)) { event in
                            HStack(spacing: 8) {
                                Text(event.kind)
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.secondary.opacity(0.18))
                                    .cornerRadius(4)
                                Text(event.detail)
                                    .font(.caption)
                                Spacer()
                                Text(event.timestamp, style: .time)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)
            }
            .padding(22)
        }
    }
}

// MARK: - Advanced Tab

private struct AdvancedTab: View {
    @EnvironmentObject var preferences: Preferences
    @State private var showResetConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Reset Settings")
                        .font(.headline)
                    Text("Restore all XLock shortcuts, glass preferences, reaction packs, and appearance options to their defaults.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button("Reset All Settings…", role: .destructive) {
                        showResetConfirm = true
                    }
                    .alert("Reset all XLock settings?", isPresented: $showResetConfirm) {
                        Button("Cancel", role: .cancel) {}
                        Button("Reset", role: .destructive) {
                            preferences.resetAll()
                        }
                    } message: {
                        Text("This will restore all settings to their default values. Captured intruder photos are not deleted.")
                    }
                }
                .padding(14)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(12)
            }
            .padding(22)
        }
    }
}

// MARK: - Helpers

private struct SelectedPhotoItem: Identifiable {
    let url: URL
    var id: URL { url }
}

private struct IntruderPhotoLightboxView: View {
    let photoURL: URL
    let photos: [URL]
    let formattedTime: String
    let onSelect: (URL) -> Void
    let onDelete: () -> Void
    let onClose: () -> Void

    private var currentIndex: Int? {
        photos.firstIndex(of: photoURL)
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Intruder Photo")
                        .font(.headline)
                    Text(formattedTime)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Close", action: onClose)
            }

            if let img = NSImage(contentsOf: photoURL) {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 520, maxHeight: 360)
                    .cornerRadius(12)
            } else {
                Text("Unable to load photo.")
                    .foregroundStyle(.secondary)
                    .frame(height: 240)
            }

            HStack {
                if let idx = currentIndex {
                    Button("← Previous") {
                        onSelect(photos[idx - 1])
                    }
                    .disabled(idx == 0)

                    Button("Next →") {
                        onSelect(photos[idx + 1])
                    }
                    .disabled(idx >= photos.count - 1)
                }

                Spacer()

                Button("Save Copy…") {
                    let panel = NSSavePanel()
                    panel.nameFieldStringValue = photoURL.lastPathComponent
                    if panel.runModal() == .OK, let dest = panel.url {
                        try? FileManager.default.removeItem(at: dest)
                        try? FileManager.default.copyItem(at: photoURL, to: dest)
                    }
                }

                Button("Delete", role: .destructive, action: onDelete)
            }
        }
        .padding(20)
        .frame(width: 560)
    }
}

private struct FlowTagsView: View {
    let items: [String]
    let onRemove: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 6)], alignment: .leading, spacing: 6) {
            ForEach(items, id: \.self) { item in
                HStack(spacing: 4) {
                    Text(item)
                        .font(.caption)
                        .lineLimit(1)
                    Button {
                        onRemove(item)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption2)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.secondary.opacity(0.16))
                .cornerRadius(6)
            }
        }
    }
}

private struct StatusBadge: View {
    let label: String
    let active: Bool
    let activeText: String
    let inactiveText: String

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(active ? Color.green : Color.orange)
                .frame(width: 8, height: 8)
            Text("\(label): \(active ? activeText : inactiveText)")
                .font(.caption.bold())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(8)
    }
}

private struct StepRow: View {
    let number: String
    let title: String
    let desc: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption.bold())
                .frame(width: 22, height: 22)
                .background(Color.accentColor.opacity(0.2))
                .foregroundColor(.accentColor)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold())
                Text(desc).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct PermissionRow: View {
    let title: String
    let detail: String
    let granted: Bool
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(granted ? .green : .orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !granted {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
            } else {
                Text("Granted")
                    .font(.caption.bold())
                    .foregroundStyle(.green)
            }
        }
        .padding(12)
        .background(Color.secondary.opacity(0.08))
        .cornerRadius(10)
    }
}
