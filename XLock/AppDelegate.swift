import Cocoa
import SwiftUI
import CoreGraphics
import LocalAuthentication

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation, NSMenuDelegate {
    var statusBarItem: NSStatusItem?
    var toggleMenuItem: NSMenuItem?
    var unlockMenuItem: NSMenuItem?
    var autoLockStatusMenuItem: NSMenuItem?
    var keepAwakeMenuItem: NSMenuItem?
    var intruderPhotoMenuItem: NSMenuItem?
    var wardLookMenu: NSMenu?
    var reactionPackMenu: NSMenu?

    var mirrorOverlay: MirrorOverlay?
    var screenMirror: ScreenMirror?
    var inputGuard: InputGuard?
    var intruderAlert: IntruderAlert?
    var lockState: LockState!

    var preferencesWindow: NSWindow?
    var onboardingWindow: NSWindow?
    var secondaryWindows: [NSWindow] = []
    var secondaryOverlays: [MirrorOverlay] = []
    var activationHotkey: GlobalHotkey?

    private var menuIsOpen = false
    private var isAuthenticating = false
    private var lockedAt: TimeInterval = 0
    private let gracePeriod: TimeInterval = 4.0
    private var activeWardLook: WardLook = .clearGlass
    private var fellBackFromLiveGlass = false
    private var sessionIntruderPhotoCount = 0
    private var transientBannerMessage: String?
    private var selectedSettingsTab: SettingsTab = .overview

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupManagers()
        setupMenuBar()
        setupHotkeys()
        setupSleepAndDisplayHandlers()
        setupIdleMonitoring()
        setupBatteryMonitoring()

        IntruderPhotoManager.shared.pruneExpiredPhotos(
            retentionDays: Preferences.shared.intruderPhotoRetentionDays
        )

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self = self else { return }
            if !self.lockState.allPermissionsReady {
                self.showOnboardingWizard()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        deactivateLock()
        IdleLockManager.shared.stopMonitoring()
        BatteryMonitor.shared.stopMonitoring()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard mirrorOverlay == nil else { return false }
        showPreferences()
        return false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard url.scheme?.lowercased() == "xlock" else { continue }
            let host = url.host?.lowercased() ?? ""
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let msg = components?.queryItems?.first(where: { $0.name == "message" })?.value

            switch host {
            case "lock":
                transientBannerMessage = msg
                if mirrorOverlay == nil { activateLock() }
            case "unlock":
                if mirrorOverlay != nil { unlockWithBiometrics() }
            case "settings":
                showPreferences()
            default:
                break
            }
        }
    }

    // MARK: - Setup

    private func setupMenuBar() {
        statusBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusBarItem?.button?.image = NSImage(
            systemSymbolName: "lock.rectangle.on.rectangle",
            accessibilityDescription: "XLock"
        )

        let menu = NSMenu()
        menu.delegate = self

        let activateCombo = Preferences.shared.activateHotkey
        toggleMenuItem = NSMenuItem(
            title: "Activate XLock (\(activateCombo.displayString))",
            action: #selector(toggleLock),
            keyEquivalent: ""
        )
        toggleMenuItem?.target = self
        menu.addItem(toggleMenuItem!)

        let unlockCombo = Preferences.shared.unlockHotkey
        unlockMenuItem = NSMenuItem(
            title: "Unlock with Touch ID / Apple Watch (\(unlockCombo.displayString))...",
            action: #selector(unlockWithBiometrics),
            keyEquivalent: ""
        )
        unlockMenuItem?.target = self
        unlockMenuItem?.isEnabled = false
        menu.addItem(unlockMenuItem!)

        menu.addItem(NSMenuItem.separator())

        // Ward Look Submenu
        let lookItem = NSMenuItem(title: "Ward Look", action: nil, keyEquivalent: "")
        let lookSub = NSMenu()
        for look in WardLook.allCases {
            let item = NSMenuItem(title: look.title, action: #selector(selectWardLook(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = look.rawValue
            lookSub.addItem(item)
        }
        lookItem.submenu = lookSub
        wardLookMenu = lookSub
        menu.addItem(lookItem)

        // Reaction Pack Submenu
        let packItem = NSMenuItem(title: "Reaction Pack", action: nil, keyEquivalent: "")
        let packSub = NSMenu()
        for pack in ReactionPack.allCases {
            let item = NSMenuItem(title: pack.title, action: #selector(selectReactionPack(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = pack.rawValue
            packSub.addItem(item)
        }
        packItem.submenu = packSub
        reactionPackMenu = packSub
        menu.addItem(packItem)

        menu.addItem(NSMenuItem.separator())

        autoLockStatusMenuItem = NSMenuItem(
            title: autoLockMenuTitle(),
            action: #selector(toggleAutoLockQuick),
            keyEquivalent: ""
        )
        autoLockStatusMenuItem?.target = self
        menu.addItem(autoLockStatusMenuItem!)

        keepAwakeMenuItem = NSMenuItem(
            title: "Keep Mac Awake: \(Preferences.shared.keepMacAwake ? "On" : "Off")",
            action: #selector(toggleKeepAwakeQuick),
            keyEquivalent: ""
        )
        keepAwakeMenuItem?.target = self
        menu.addItem(keepAwakeMenuItem!)

        intruderPhotoMenuItem = NSMenuItem(
            title: "Intruder Photo: \(Preferences.shared.intruderPhotoEnabled ? "On" : "Off")",
            action: #selector(toggleIntruderPhotoQuick),
            keyEquivalent: ""
        )
        intruderPhotoMenuItem?.target = self
        menu.addItem(intruderPhotoMenuItem!)

        menu.addItem(NSMenuItem.separator())

        let prefsItem = NSMenuItem(title: "Settings...", action: #selector(showPreferences), keyEquivalent: ",")
        prefsItem.target = self
        menu.addItem(prefsItem)

        let wizardItem = NSMenuItem(title: "Permissions Setup Wizard...", action: #selector(showOnboardingWizard), keyEquivalent: "")
        wizardItem.target = self
        menu.addItem(wizardItem)

        let updatesItem = NSMenuItem(title: "Check for Updates...", action: #selector(checkForUpdates), keyEquivalent: "")
        updatesItem.target = self
        menu.addItem(updatesItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit XLock", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusBarItem?.menu = menu
    }

    private func autoLockMenuTitle() -> String {
        let mins = Preferences.shared.autoLockIdleMinutes
        return mins > 0 ? "Auto-Lock: \(mins)m idle" : "Auto-Lock: Off"
    }

    @objc private func selectWardLook(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let look = WardLook(rawValue: raw) else { return }

        if look == .liveGlass && !CGPreflightScreenCaptureAccess() {
            CGRequestScreenCaptureAccess()
            lockState.recheckPermissions()
            if !CGPreflightScreenCaptureAccess() {
                return
            }
        }
        Preferences.shared.wardLook = look
        if mirrorOverlay != nil {
            applyEffectiveWardLook()
        }
        updateMenuTitles()
    }

    @objc private func selectReactionPack(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let pack = ReactionPack(rawValue: raw) else { return }
        Preferences.shared.reactionPack = pack
        updateMenuTitles()
    }

    @objc private func toggleAutoLockQuick() {
        let current = Preferences.shared.autoLockIdleMinutes
        if current == 0 {
            Preferences.shared.autoLockIdleMinutes = 5
        } else if current == 5 {
            Preferences.shared.autoLockIdleMinutes = 10
        } else {
            Preferences.shared.autoLockIdleMinutes = 0
        }
        autoLockStatusMenuItem?.title = autoLockMenuTitle()
    }

    @objc private func toggleKeepAwakeQuick() {
        Preferences.shared.keepMacAwake.toggle()
        keepAwakeMenuItem?.title = "Keep Mac Awake: \(Preferences.shared.keepMacAwake ? "On" : "Off")"
        if mirrorOverlay != nil {
            if Preferences.shared.keepMacAwake {
                PowerManager.shared.preventSleep()
            } else {
                PowerManager.shared.allowSleep()
            }
        }
    }

    @objc private func toggleIntruderPhotoQuick() {
        guard mirrorOverlay == nil else { return }
        if !Preferences.shared.intruderPhotoEnabled {
            IntruderPhotoManager.shared.requestCameraPermission { [weak self] granted in
                if granted {
                    Preferences.shared.intruderPhotoEnabled = true
                }
                self?.lockState.recheckPermissions()
                self?.updateMenuTitles()
            }
        } else {
            Preferences.shared.intruderPhotoEnabled = false
            updateMenuTitles()
        }
    }

    @objc private func checkForUpdates() {
        if let url = URL(string: "https://github.com/shubhransh-gupta/xlock/releases/latest") {
            NSWorkspace.shared.open(url)
        }
    }

    private func setupManagers() {
        inputGuard = InputGuard()
        intruderAlert = IntruderAlert()

        lockState = LockState()
        lockState.onToggle = { [weak self] in self?.toggleLock() }
        lockState.recheckPermissions()

        Preferences.shared.onShortcutsChanged = { [weak self] in
            Task { @MainActor [weak self] in
                self?.setupHotkeys()
                self?.updateMenuTitles()
                self?.mirrorOverlay?.updateUnlockHint(Preferences.shared.unlockHotkey.displayString)
            }
        }

        Preferences.shared.onAppearanceChanged = { [weak self] in
            Task { @MainActor [weak self] in
                self?.applyWindowTheme()
            }
        }
    }

    private func applyWindowTheme() {
        guard let window = preferencesWindow else { return }
        switch Preferences.shared.appTheme {
        case .system:
            window.appearance = nil
        case .light:
            window.appearance = NSAppearance(named: .aqua)
        case .dark:
            window.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func updateMenuTitles() {
        let activateCombo = Preferences.shared.activateHotkey
        let unlockCombo = Preferences.shared.unlockHotkey
        if mirrorOverlay != nil {
            toggleMenuItem?.title = "Deactivate XLock"
        } else {
            toggleMenuItem?.title = "Activate XLock (\(activateCombo.displayString))"
        }
        unlockMenuItem?.title = "Unlock with Touch ID / Apple Watch (\(unlockCombo.displayString))..."
        autoLockStatusMenuItem?.title = autoLockMenuTitle()
        keepAwakeMenuItem?.title = "Keep Mac Awake: \(Preferences.shared.keepMacAwake ? "On" : "Off")"
        intruderPhotoMenuItem?.title = "Intruder Photo: \(Preferences.shared.intruderPhotoEnabled ? "On" : "Off")"
        intruderPhotoMenuItem?.isEnabled = (mirrorOverlay == nil)

        if let lookSub = wardLookMenu {
            for item in lookSub.items {
                item.state = (item.representedObject as? String == Preferences.shared.wardLook.rawValue) ? .on : .off
            }
        }
        if let packSub = reactionPackMenu {
            for item in packSub.items {
                item.state = (item.representedObject as? String == Preferences.shared.reactionPack.rawValue) ? .on : .off
            }
        }
    }

    private func setupHotkeys() {
        activationHotkey = nil
        let combo = Preferences.shared.activateHotkey
        activationHotkey = GlobalHotkey(
            keyCode: UInt32(combo.keyCode),
            modifiers: combo.carbonModifiers
        ) { [weak self] in
            self?.toggleLock()
        }

        if let guard_ = inputGuard {
            guard_.setUnlockCombo(Preferences.shared.unlockHotkey)
            guard_.setEmergencyExit(
                enabled: Preferences.shared.emergencyExitEnabled,
                combo: Preferences.shared.emergencyExitHotkey
            )
            guard_.setAppleWatchTapUnlock(enabled: Preferences.shared.appleWatchTapUnlock)
            guard_.setAndroidWatchTapUnlock(enabled: Preferences.shared.androidWatchTapUnlock)
            guard_.setSafeScrollEnabled(Preferences.shared.safeScrollEnabled)
        }
    }

    private func setupSleepAndDisplayHandlers() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(systemWillSleep),
                           name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(systemWillSleep),
                           name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(systemDidWake),
                           name: NSWorkspace.didWakeNotification, object: nil)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(displayParametersDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    private func setupIdleMonitoring() {
        IdleLockManager.shared.isLockActive = { [weak self] in
            self?.mirrorOverlay != nil
        }
        IdleLockManager.shared.onAutoLockTriggered = { [weak self] in
            guard let self, self.mirrorOverlay == nil else { return }
            self.activateLock()
        }
        IdleLockManager.shared.startMonitoring()
    }

    private func setupBatteryMonitoring() {
        BatteryMonitor.shared.onPowerStateChanged = { [weak self] in
            guard let self, self.mirrorOverlay != nil else { return }
            self.applyEffectiveWardLook()
        }
        BatteryMonitor.shared.onPowerUnplugged = { [weak self] in
            guard let self, self.mirrorOverlay != nil, Preferences.shared.powerUnplugAlertEnabled else { return }
            SecurityAuditLog.shared.record(kind: "Power Tamper", detail: "Charger unplugged while locked")
            NSSound(named: "Sosumi")?.play()
            self.intruderAlert?.trigger(
                on: NSScreen.main ?? NSScreen.screens.first,
                pack: .grumpyOldMan,
                cooldown: 0.5,
                customSoundPath: ""
            )
            if Preferences.shared.intruderPhotoEnabled {
                self.sessionIntruderPhotoCount += 1
                IntruderPhotoManager.shared.capturePhoto()
            }
        }
        BatteryMonitor.shared.startMonitoring()
    }

    private func computeEffectiveWardLook() -> WardLook {
        guard Preferences.shared.wardLook == .liveGlass else { return .clearGlass }
        guard CGPreflightScreenCaptureAccess() else { return .clearGlass }
        if Preferences.shared.clearGlassOnLowBattery,
           BatteryMonitor.shared.isLowBattery(thresholdPercent: Preferences.shared.lowBatteryThreshold) {
            return .clearGlass
        }
        return .liveGlass
    }

    private func applyEffectiveWardLook() {
        guard let overlay = mirrorOverlay else { return }
        let desired = computeEffectiveWardLook()
        guard desired != activeWardLook else { return }
        activeWardLook = desired
        overlay.applyWardLook(desired)

        if desired == .liveGlass {
            let mirror = ScreenMirror(imageView: overlay.imageView)
            mirror.delegate = self
            screenMirror = mirror
            mirror.startCapture(excludingWindow: overlay.window)
        } else {
            screenMirror?.stopCapture()
            screenMirror = nil
        }
    }

    // MARK: - Lock Toggle

    @objc func toggleLock() {
        if mirrorOverlay != nil {
            deactivateLock()
        } else {
            activateLock()
        }
    }

    func activateLock() {
        guard InputGuard.permissionsReady() else {
            InputGuard.requestPermissions()
            showPermissionAlert()
            return
        }

        IdleLockManager.shared.dismissCountdown()
        fellBackFromLiveGlass = false
        sessionIntruderPhotoCount = 0

        let screen = NSScreen.main ?? NSScreen.screens.first
        let frame = screen?.frame ?? .zero
        let effectiveLook = computeEffectiveWardLook()
        activeWardLook = effectiveLook

        let banner = transientBannerMessage ?? Preferences.shared.customLockBanner
        let overlay = MirrorOverlay(
            screenFrame: frame,
            wardLook: effectiveLook,
            unlockShortcutText: Preferences.shared.unlockHotkey.displayString,
            showPhotoNotice: Preferences.shared.intruderPhotoEnabled && Preferences.shared.showIntruderPhotoNotice,
            bannerMessage: banner,
            showAgentStatus: Preferences.shared.showAgentStatusHUD
        )
        mirrorOverlay = overlay

        updateMenuTitles()
        unlockMenuItem?.isEnabled = true

        installSecondaryDisplays(excluding: screen)

        if effectiveLook == .liveGlass {
            let mirror = ScreenMirror(imageView: overlay.imageView)
            mirror.delegate = self
            screenMirror = mirror
            mirror.startCapture(excludingWindow: overlay.window)
        }

        guard let guard_ = inputGuard else {
            deactivateLock()
            return
        }

        let emergency = (
            enabled: Preferences.shared.emergencyExitEnabled,
            combo: Preferences.shared.emergencyExitHotkey
        )
        guard guard_.install(
            overlayWindow: overlay.window,
            unlock: Preferences.shared.unlockHotkey,
            emergencyExit: emergency,
            watchTapUnlock: Preferences.shared.appleWatchTapUnlock
        ) else {
            showInputLockFailedAlert()
            deactivateLock()
            return
        }
        guard_.setAndroidWatchTapUnlock(enabled: Preferences.shared.androidWatchTapUnlock)
        guard_.setSafeScrollEnabled(Preferences.shared.safeScrollEnabled)

        if Preferences.shared.privacyMaskEnabled {
            PrivacyMaskManager.shared.startMasking(appNames: Preferences.shared.privacyMaskedApps)
        }

        guard_.onUnlockHotkey = { [weak self] in self?.unlockWithBiometrics() }
        guard_.onWatchTapUnlock = { [weak self] in self?.unlockWithWatchOnly() }
        guard_.onEmergencyExit = { [weak self] in self?.deactivateLock() }
        guard_.onKeyboardIntrusion = { [weak self] in
            guard let self, !self.isAuthenticating else { return }
            guard ProcessInfo.processInfo.systemUptime - self.lockedAt > self.gracePeriod else { return }
            let prefs = Preferences.shared
            SecurityAuditLog.shared.record(kind: "Keyboard", detail: "Blocked keystroke attempt while locked")
            self.mirrorOverlay?.showIntrusionReaction(
                pack: prefs.reactionPack,
                customImagePath: prefs.customReactionImagePath
            )
            if prefs.appleWatchTapUnlock && self.activeWardLook == .clearGlass {
                self.mirrorOverlay?.flashUnlockHint()
            }
        }
        guard_.onPointerIntrusion = { [weak self] in
            guard let self, !self.isAuthenticating else { return }
            guard ProcessInfo.processInfo.systemUptime - self.lockedAt > self.gracePeriod else { return }
            let prefs = Preferences.shared
            SecurityAuditLog.shared.record(kind: "Pointer", detail: "Blocked mouse/trackpad attempt while locked")
            self.mirrorOverlay?.showIntrusionReaction(
                pack: prefs.reactionPack,
                customImagePath: prefs.customReactionImagePath
            )
            self.intruderAlert?.trigger(
                on: screen,
                pack: prefs.reactionPack,
                cooldown: prefs.reactionCooldownSeconds,
                customSoundPath: prefs.customReactionSoundPath
            )
            if prefs.appleWatchTapUnlock && self.activeWardLook == .clearGlass {
                self.mirrorOverlay?.flashUnlockHint()
            }
        }

        if Preferences.shared.keepMacAwake {
            PowerManager.shared.preventSleep()
        }

        if Preferences.shared.showAgentStatusHUD || Preferences.shared.notifyOnAgentFinish || Preferences.shared.allowSleepAfterAgentFinish {
            AgentActivityMonitor.shared.onStatusUpdate = { [weak self] text in
                self?.mirrorOverlay?.updateAgentStatus(text)
            }
            AgentActivityMonitor.shared.onAgentFinished = { agentName in
                if Preferences.shared.notifyOnAgentFinish {
                    AgentActivityMonitor.shared.sendFinishNotification(agentName: agentName)
                }
                if Preferences.shared.allowSleepAfterAgentFinish {
                    PowerManager.shared.allowSleep()
                }
            }
            AgentActivityMonitor.shared.startMonitoring()
        }

        lockedAt = ProcessInfo.processInfo.systemUptime
        lockState.isLocked = true
        SecurityAuditLog.shared.record(kind: "Lock", detail: "Activated (\(effectiveLook.title))")
    }

    func deactivateLock() {
        guard mirrorOverlay != nil else { return }

        let capturedCount = sessionIntruderPhotoCount
        let didFallback = fellBackFromLiveGlass
        sessionIntruderPhotoCount = 0
        fellBackFromLiveGlass = false
        transientBannerMessage = nil

        PowerManager.shared.allowSleep()
        AgentActivityMonitor.shared.stopMonitoring()
        PrivacyMaskManager.shared.stopMasking()
        inputGuard?.uninstall()
        screenMirror?.stopCapture()
        screenMirror = nil

        clearSecondaryDisplays()

        mirrorOverlay?.window.close()
        mirrorOverlay = nil

        updateMenuTitles()
        unlockMenuItem?.isEnabled = false
        lockState.isLocked = false
        SecurityAuditLog.shared.record(kind: "Unlock", detail: "Lock deactivated")

        if capturedCount > 0 {
            showPostUnlockPhotoAlert(count: capturedCount)
        } else if didFallback {
            showLiveGlassFallbackAlert()
        }
    }

    // MARK: - Secondary Displays & Screen Changes

    private func clearSecondaryDisplays() {
        for w in secondaryWindows { w.close() }
        secondaryWindows.removeAll()
        for o in secondaryOverlays { o.window.close() }
        secondaryOverlays.removeAll()
        inputGuard?.clearSecondaryOverlays()
    }

    private func installSecondaryDisplays(excluding primary: NSScreen?) {
        clearSecondaryDisplays()
        let level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))

        for screen in NSScreen.screens where screen != primary {
            switch Preferences.shared.secondaryDisplayMode {
            case .blackOut:
                let w = NSWindow(contentRect: screen.frame, styleMask: [.borderless],
                                 backing: .buffered, defer: false)
                w.isReleasedWhenClosed = false
                w.level = level
                w.isOpaque = true
                w.backgroundColor = .black
                w.hasShadow = false
                w.ignoresMouseEvents = true
                w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
                w.makeKeyAndOrderFront(nil)
                inputGuard?.registerSecondaryOverlay(CGWindowID(w.windowNumber))
                secondaryWindows.append(w)

            case .showAsIs:
                let sec = MirrorOverlay(
                    screenFrame: screen.frame,
                    wardLook: .clearGlass,
                    unlockShortcutText: Preferences.shared.unlockHotkey.displayString,
                    showPhotoNotice: false,
                    isSecondary: true
                )
                inputGuard?.registerSecondaryOverlay(CGWindowID(sec.window.windowNumber))
                secondaryOverlays.append(sec)
            }
        }
    }

    @objc private func displayParametersDidChange() {
        guard mirrorOverlay != nil else { return }
        let primary = NSScreen.main ?? NSScreen.screens.first
        if let primary {
            mirrorOverlay?.window.setFrame(primary.frame, display: true)
        }
        installSecondaryDisplays(excluding: primary)
    }

    // MARK: - Biometric Unlock (Touch ID, Apple Watch, Password)

    @objc func unlockWithBiometrics() {
        guard mirrorOverlay != nil else { return }

        isAuthenticating = true
        mirrorOverlay?.window.level = .screenSaver
        for w in secondaryWindows { w.level = .screenSaver }
        for o in secondaryOverlays { o.window.level = .screenSaver }

        let hostName = Host.current().localizedName ?? "your Mac"
        Authenticator.shared.evaluateUnlock(reason: "unlock \(hostName) with XLock") { [weak self] success, evalError in
            guard let self else { return }
            self.isAuthenticating = false
            if success, self.mirrorOverlay != nil {
                self.deactivateLock()
            } else if self.mirrorOverlay != nil {
                let shield = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
                self.mirrorOverlay?.window.level = shield
                for w in self.secondaryWindows { w.level = shield }
                for o in self.secondaryOverlays { o.window.level = shield }

                if Preferences.shared.intruderPhotoEnabled, self.shouldCapturePhoto(for: evalError) {
                    SecurityAuditLog.shared.record(kind: "Auth Failed", detail: "Failed unlock attempt (photo captured)")
                    self.sessionIntruderPhotoCount += 1
                    IntruderPhotoManager.shared.capturePhoto()
                } else if self.shouldCapturePhoto(for: evalError) {
                    SecurityAuditLog.shared.record(kind: "Auth Failed", detail: "Failed unlock attempt")
                }
            }
        }
    }

    func unlockWithWatchOnly() {
        guard mirrorOverlay != nil else { return }
        guard ProcessInfo.processInfo.systemUptime - lockedAt > 1.5 else { return }

        if Preferences.shared.androidWatchTapUnlock, !Preferences.shared.pairedAndroidWatchUUID.isEmpty {
            isAuthenticating = true
            AndroidWatchManager.shared.verifyWatchProximity(
                targetUUIDString: Preferences.shared.pairedAndroidWatchUUID,
                minRSSI: Preferences.shared.androidWatchRSSIThreshold
            ) { [weak self] success, _ in
                guard let self else { return }
                self.isAuthenticating = false
                if success, self.mirrorOverlay != nil {
                    SecurityAuditLog.shared.record(
                        kind: "Android Watch",
                        detail: "Unlocked via \(Preferences.shared.pairedAndroidWatchName)"
                    )
                    self.deactivateLock()
                    return
                }
                if Preferences.shared.appleWatchTapUnlock {
                    self.triggerAppleWatchUnlock()
                }
            }
            return
        }

        if Preferences.shared.appleWatchTapUnlock {
            triggerAppleWatchUnlock()
        }
    }

    private func triggerAppleWatchUnlock() {
        guard mirrorOverlay != nil else { return }
        isAuthenticating = true
        let hostName = Host.current().localizedName ?? "your Mac"
        Authenticator.shared.evaluateWatchOnlyUnlock(reason: "unlock \(hostName) with XLock") { [weak self] success, _ in
            guard let self else { return }
            self.isAuthenticating = false
            if success, self.mirrorOverlay != nil {
                self.deactivateLock()
            }
        }
    }

    private func shouldCapturePhoto(for error: Error?) -> Bool {
        guard let laError = error as? LAError else { return true }
        switch laError.code {
        case .userCancel, .appCancel, .systemCancel:
            return false
        default:
            return true
        }
    }

    // MARK: - Sleep / Wake

    @objc private func systemWillSleep() {
        guard mirrorOverlay != nil else { return }
        deactivateLock()
    }

    @objc private func systemDidWake() {
        guard mirrorOverlay != nil, inputGuard?.isLocked != true else { return }
        deactivateLock()
    }

    // MARK: - Settings

    @objc func showOnboardingWizard() {
        lockState.recheckPermissions()
        if let window = onboardingWindow {
            bringWindowToFront(window)
            return
        }

        let root = OnboardingView { [weak self] in
            self?.onboardingWindow?.close()
            self?.onboardingWindow = nil
            self?.showPreferences()
        }
        .environmentObject(lockState)
        .environmentObject(Preferences.shared)

        let hosting = NSHostingController(rootView: root)
        let window = NSWindow(contentViewController: hosting)
        window.title = "XLock Setup"
        window.styleMask = [.titled, .closable]
        window.setContentSize(NSSize(width: 520, height: 420))
        window.center()
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace]
        window.delegate = self
        onboardingWindow = window
        bringWindowToFront(window)
    }

    private func bringWindowToFront(_ window: NSWindow) {
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func showPreferences() {
        openPreferences(tab: .overview)
    }

    func openPreferences(tab: SettingsTab) {
        lockState.recheckPermissions()
        selectedSettingsTab = tab

        if let window = preferencesWindow {
            bringWindowToFront(window)
            NotificationCenter.default.post(name: .xlockSelectSettingsTab, object: tab)
            return
        }

        let root = SettingsView(initialTab: tab)
            .environmentObject(lockState)
            .environmentObject(Preferences.shared)
            .environmentObject(IntruderPhotoManager.shared)
            .environmentObject(SecurityAuditLog.shared)
            .environmentObject(AndroidWatchManager.shared)

        let hosting = NSHostingController(rootView: root)
        let window = NSWindow(contentViewController: hosting)
        window.title = "XLock Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 660, height: 520))
        window.center()
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace]
        window.delegate = self
        preferencesWindow = window
        applyWindowTheme()
        bringWindowToFront(window)
    }

    // MARK: - Alerts

    private func showPermissionAlert() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.messageText = "Permissions Required"
        alert.informativeText = """
            XLock needs Accessibility and Input Monitoring permissions to lock your \
            keyboard, mouse, and trackpad.
            """
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Setup Wizard")
        alert.addButton(withTitle: "Cancel")
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            openPreferences(tab: .permissions)
        } else if response == .alertSecondButtonReturn {
            showOnboardingWizard()
        } else if preferencesWindow == nil && onboardingWindow == nil {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    private func showInputLockFailedAlert() {
        let alert = NSAlert()
        alert.messageText = "Could Not Lock Input"
        alert.informativeText = """
            XLock could not install the input lock. Check Accessibility and \
            Input Monitoring permissions in System Settings.
            """
        alert.alertStyle = .critical
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private func showPostUnlockPhotoAlert(count: Int) {
        let alert = NSAlert()
        alert.messageText = count == 1
            ? "1 Failed Unlock Photographed"
            : "\(count) Failed Unlocks Photographed"
        alert.informativeText = "Someone failed to unlock XLock while you were away. Photos are stored locally on your Mac."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "View Photos")
        alert.addButton(withTitle: "Dismiss")
        if alert.runModal() == .alertFirstButtonReturn {
            openPreferences(tab: .intruderPhoto)
        }
    }

    private func showLiveGlassFallbackAlert() {
        let alert = NSAlert()
        alert.messageText = "Switched to Clear Glass"
        alert.informativeText = """
            Screen Recording permission was turned off while locked, so XLock switched \
            to Clear Glass and kept your Mac locked.
            """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    // MARK: - Menu

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem === intruderPhotoMenuItem {
            return mirrorOverlay == nil
        }
        return true
    }

    func menuWillOpen(_ menu: NSMenu) {
        menuIsOpen = true
        updateMenuTitles()
        mirrorOverlay?.window.level = .popUpMenu
        for w in secondaryWindows { w.level = .popUpMenu }
        for o in secondaryOverlays { o.window.level = .popUpMenu }
    }

    func menuDidClose(_ menu: NSMenu) {
        menuIsOpen = false
        let shield = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        mirrorOverlay?.window.level = shield
        for w in secondaryWindows { w.level = shield }
        for o in secondaryOverlays { o.window.level = shield }
    }

    @objc func quitApp() {
        deactivateLock()
        NSApp.terminate(nil)
    }
}

extension AppDelegate: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === preferencesWindow {
            preferencesWindow = nil
        } else if notification.object as? NSWindow === onboardingWindow {
            onboardingWindow = nil
        }
        if preferencesWindow == nil && onboardingWindow == nil {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    func windowDidBecomeKey(_ notification: Notification) {
        if notification.object as? NSWindow === preferencesWindow {
            lockState.recheckPermissions()
        }
    }
}

extension AppDelegate: ScreenMirrorDelegate {
    func screenMirrorDidStop(_ mirror: ScreenMirror, error: Error?) {
        guard mirrorOverlay != nil, mirror === screenMirror else { return }
        // Wardlume v1.9.0 safety: fall back to Clear Glass and stay locked
        screenMirror = nil
        activeWardLook = .clearGlass
        mirrorOverlay?.applyWardLook(.clearGlass)
        fellBackFromLiveGlass = true
    }
}
