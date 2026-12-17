import SwiftUI
import Combine

enum WardLook: String, CaseIterable, Identifiable, Codable {
    case clearGlass
    case liveGlass

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clearGlass: return "Clear Glass"
        case .liveGlass: return "Live Glass"
        }
    }

    var subtitle: String {
        switch self {
        case .clearGlass: return "See-through shield drawn by macOS. No Screen Recording needed."
        case .liveGlass: return "Refracting live desktop mirror via ScreenCaptureKit."
        }
    }
}

enum SecondaryDisplayMode: String, CaseIterable, Identifiable, Codable {
    case blackOut
    case showAsIs

    var id: String { rawValue }

    var title: String {
        switch self {
        case .blackOut: return "Black out"
        case .showAsIs: return "Show as-is (locked)"
        }
    }
}

enum ReactionPack: String, CaseIterable, Identifiable, Codable {
    case silentProfessional
    case wizard
    case grumpyOldMan
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .silentProfessional: return "Silent Professional"
        case .wizard: return "Wizard"
        case .grumpyOldMan: return "Grumpy Old Man"
        case .custom: return "Custom"
        }
    }

    var description: String {
        switch self {
        case .silentProfessional: return "Quiet watching eye and subtle red pulse."
        case .wizard: return "Arcane shield warning: \"You shall not pass!\""
        case .grumpyOldMan: return "Grumpy desk guardian: \"Hands off the keyboard!\""
        case .custom: return "Use your own image and sound effect."
        }
    }
}

enum AppTheme: String, CaseIterable, Identifiable, Codable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Match System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum AppAccent: String, CaseIterable, Identifiable, Codable {
    case teal
    case blue
    case violet
    case graphite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .teal: return "Teal"
        case .blue: return "Blue"
        case .violet: return "Violet"
        case .graphite: return "Graphite"
        }
    }

    var color: Color {
        switch self {
        case .teal: return .teal
        case .blue: return .blue
        case .violet: return .purple
        case .graphite: return .gray
        }
    }
}

@MainActor
final class Preferences: ObservableObject {
    static let shared = Preferences()

    private enum Keys {
        static let keepMacAwake = "keepMacAwake"
        static let launchAtLogin = "launchAtLogin"
        static let autoLockIdleMinutes = "autoLockIdleMinutes"
        static let appleWatchTapUnlock = "appleWatchTapUnlock"
        static let androidWatchTapUnlock = "androidWatchTapUnlock"
        static let blackoutSecondaryScreens = "blackoutSecondaryScreens"
        static let secondaryDisplayMode = "secondaryDisplayMode"
        static let activateHotkey = "activateHotkey"
        static let unlockHotkey = "unlockHotkey"
        static let emergencyExitEnabled = "emergencyExitEnabled"
        static let emergencyExitHotkey = "emergencyExitHotkey"
        static let wardLook = "wardLook"
        static let clearGlassOnLowBattery = "clearGlassOnLowBattery"
        static let lowBatteryThreshold = "lowBatteryThreshold"
        static let reactionPack = "reactionPack"
        static let customReactionImagePath = "customReactionImagePath"
        static let customReactionSoundPath = "customReactionSoundPath"
        static let reactionCooldownSeconds = "reactionCooldownSeconds"
        static let intruderPhotoEnabled = "intruderPhotoEnabled"
        static let showIntruderPhotoNotice = "showIntruderPhotoNotice"
        static let intruderPhotoRetentionDays = "intruderPhotoRetentionDays"
        static let appTheme = "appTheme"
        static let appAccent = "appAccent"
        static let safeScrollEnabled = "safeScrollEnabled"
        static let privacyMaskEnabled = "privacyMaskEnabled"
        static let privacyMaskedApps = "privacyMaskedApps"
        static let customLockBanner = "customLockBanner"
        static let showAgentStatusHUD = "showAgentStatusHUD"
        static let notifyOnAgentFinish = "notifyOnAgentFinish"
        static let allowSleepAfterAgentFinish = "allowSleepAfterAgentFinish"
        static let powerUnplugAlertEnabled = "powerUnplugAlertEnabled"
        static let hasPreviouslyGrantedPermissions = "hasPreviouslyGrantedPermissions"
        static let pairedAndroidWatchUUID = "pairedAndroidWatchUUID"
        static let pairedAndroidWatchName = "pairedAndroidWatchName"
        static let androidWatchRSSIThreshold = "androidWatchRSSIThreshold"
    }

    @Published var keepMacAwake: Bool {
        didSet { UserDefaults.standard.set(keepMacAwake, forKey: Keys.keepMacAwake) }
    }

    @Published var launchAtLogin: Bool {
        didSet {
            UserDefaults.standard.set(launchAtLogin, forKey: Keys.launchAtLogin)
            LaunchAtLoginManager.isEnabled = launchAtLogin
        }
    }

    @Published var autoLockIdleMinutes: Int {
        didSet { UserDefaults.standard.set(autoLockIdleMinutes, forKey: Keys.autoLockIdleMinutes) }
    }

    @Published var appleWatchTapUnlock: Bool {
        didSet {
            UserDefaults.standard.set(appleWatchTapUnlock, forKey: Keys.appleWatchTapUnlock)
            onShortcutsChanged?()
        }
    }

    @Published var androidWatchTapUnlock: Bool {
        didSet {
            UserDefaults.standard.set(androidWatchTapUnlock, forKey: Keys.androidWatchTapUnlock)
            onShortcutsChanged?()
        }
    }

    @Published var secondaryDisplayMode: SecondaryDisplayMode {
        didSet { UserDefaults.standard.set(secondaryDisplayMode.rawValue, forKey: Keys.secondaryDisplayMode) }
    }

    var blackoutSecondaryScreens: Bool {
        get { secondaryDisplayMode == .blackOut }
        set { secondaryDisplayMode = newValue ? .blackOut : .showAsIs }
    }

    @Published var wardLook: WardLook {
        didSet { UserDefaults.standard.set(wardLook.rawValue, forKey: Keys.wardLook) }
    }

    @Published var clearGlassOnLowBattery: Bool {
        didSet { UserDefaults.standard.set(clearGlassOnLowBattery, forKey: Keys.clearGlassOnLowBattery) }
    }

    @Published var lowBatteryThreshold: Int {
        didSet { UserDefaults.standard.set(lowBatteryThreshold, forKey: Keys.lowBatteryThreshold) }
    }

    @Published var reactionPack: ReactionPack {
        didSet { UserDefaults.standard.set(reactionPack.rawValue, forKey: Keys.reactionPack) }
    }

    @Published var customReactionImagePath: String {
        didSet { UserDefaults.standard.set(customReactionImagePath, forKey: Keys.customReactionImagePath) }
    }

    @Published var customReactionSoundPath: String {
        didSet { UserDefaults.standard.set(customReactionSoundPath, forKey: Keys.customReactionSoundPath) }
    }

    @Published var reactionCooldownSeconds: Double {
        didSet { UserDefaults.standard.set(reactionCooldownSeconds, forKey: Keys.reactionCooldownSeconds) }
    }

    @Published var intruderPhotoEnabled: Bool {
        didSet { UserDefaults.standard.set(intruderPhotoEnabled, forKey: Keys.intruderPhotoEnabled) }
    }

    @Published var showIntruderPhotoNotice: Bool {
        didSet { UserDefaults.standard.set(showIntruderPhotoNotice, forKey: Keys.showIntruderPhotoNotice) }
    }

    @Published var intruderPhotoRetentionDays: Int {
        didSet { UserDefaults.standard.set(intruderPhotoRetentionDays, forKey: Keys.intruderPhotoRetentionDays) }
    }

    @Published var appTheme: AppTheme {
        didSet {
            UserDefaults.standard.set(appTheme.rawValue, forKey: Keys.appTheme)
            onAppearanceChanged?()
        }
    }

    @Published var appAccent: AppAccent {
        didSet {
            UserDefaults.standard.set(appAccent.rawValue, forKey: Keys.appAccent)
            onAppearanceChanged?()
        }
    }

    @Published var safeScrollEnabled: Bool {
        didSet {
            UserDefaults.standard.set(safeScrollEnabled, forKey: Keys.safeScrollEnabled)
            onShortcutsChanged?()
        }
    }

    @Published var privacyMaskEnabled: Bool {
        didSet { UserDefaults.standard.set(privacyMaskEnabled, forKey: Keys.privacyMaskEnabled) }
    }

    @Published var privacyMaskedApps: [String] {
        didSet { UserDefaults.standard.set(privacyMaskedApps, forKey: Keys.privacyMaskedApps) }
    }

    @Published var customLockBanner: String {
        didSet { UserDefaults.standard.set(customLockBanner, forKey: Keys.customLockBanner) }
    }

    @Published var showAgentStatusHUD: Bool {
        didSet { UserDefaults.standard.set(showAgentStatusHUD, forKey: Keys.showAgentStatusHUD) }
    }

    @Published var notifyOnAgentFinish: Bool {
        didSet { UserDefaults.standard.set(notifyOnAgentFinish, forKey: Keys.notifyOnAgentFinish) }
    }

    @Published var allowSleepAfterAgentFinish: Bool {
        didSet { UserDefaults.standard.set(allowSleepAfterAgentFinish, forKey: Keys.allowSleepAfterAgentFinish) }
    }

    @Published var powerUnplugAlertEnabled: Bool {
        didSet { UserDefaults.standard.set(powerUnplugAlertEnabled, forKey: Keys.powerUnplugAlertEnabled) }
    }

    @Published var hasPreviouslyGrantedPermissions: Bool {
        didSet { UserDefaults.standard.set(hasPreviouslyGrantedPermissions, forKey: Keys.hasPreviouslyGrantedPermissions) }
    }

    @Published var pairedAndroidWatchUUID: String {
        didSet { UserDefaults.standard.set(pairedAndroidWatchUUID, forKey: Keys.pairedAndroidWatchUUID) }
    }

    @Published var pairedAndroidWatchName: String {
        didSet { UserDefaults.standard.set(pairedAndroidWatchName, forKey: Keys.pairedAndroidWatchName) }
    }

    @Published var androidWatchRSSIThreshold: Int {
        didSet { UserDefaults.standard.set(androidWatchRSSIThreshold, forKey: Keys.androidWatchRSSIThreshold) }
    }

    @Published var emergencyExitEnabled: Bool {
        didSet {
            UserDefaults.standard.set(emergencyExitEnabled, forKey: Keys.emergencyExitEnabled)
            onShortcutsChanged?()
        }
    }

    @Published var activateHotkey: HotkeyCombo {
        didSet {
            if let data = try? JSONEncoder().encode(activateHotkey) {
                UserDefaults.standard.set(data, forKey: Keys.activateHotkey)
            }
            onShortcutsChanged?()
        }
    }

    @Published var unlockHotkey: HotkeyCombo {
        didSet {
            if let data = try? JSONEncoder().encode(unlockHotkey) {
                UserDefaults.standard.set(data, forKey: Keys.unlockHotkey)
            }
            onShortcutsChanged?()
        }
    }

    @Published var emergencyExitHotkey: HotkeyCombo {
        didSet {
            if let data = try? JSONEncoder().encode(emergencyExitHotkey) {
                UserDefaults.standard.set(data, forKey: Keys.emergencyExitHotkey)
            }
            onShortcutsChanged?()
        }
    }

    var onShortcutsChanged: (() -> Void)?
    var onAppearanceChanged: (() -> Void)?

    private init() {
        let defaults = UserDefaults.standard

        if defaults.object(forKey: Keys.keepMacAwake) == nil {
            defaults.set(true, forKey: Keys.keepMacAwake)
        }
        if defaults.object(forKey: Keys.clearGlassOnLowBattery) == nil {
            defaults.set(true, forKey: Keys.clearGlassOnLowBattery)
        }
        if defaults.object(forKey: Keys.lowBatteryThreshold) == nil {
            defaults.set(15, forKey: Keys.lowBatteryThreshold)
        }
        if defaults.object(forKey: Keys.reactionCooldownSeconds) == nil {
            defaults.set(3.0, forKey: Keys.reactionCooldownSeconds)
        }
        if defaults.object(forKey: Keys.showIntruderPhotoNotice) == nil {
            defaults.set(true, forKey: Keys.showIntruderPhotoNotice)
        }
        if defaults.object(forKey: Keys.intruderPhotoRetentionDays) == nil {
            defaults.set(30, forKey: Keys.intruderPhotoRetentionDays)
        }
        if defaults.object(forKey: Keys.privacyMaskEnabled) == nil {
            defaults.set(true, forKey: Keys.privacyMaskEnabled)
        }
        if defaults.object(forKey: Keys.privacyMaskedApps) == nil {
            defaults.set(["1Password", "Messages", "Mail", "Slack"], forKey: Keys.privacyMaskedApps)
        }
        if defaults.object(forKey: Keys.showAgentStatusHUD) == nil {
            defaults.set(true, forKey: Keys.showAgentStatusHUD)
        }
        if defaults.object(forKey: Keys.notifyOnAgentFinish) == nil {
            defaults.set(true, forKey: Keys.notifyOnAgentFinish)
        }
        if defaults.object(forKey: Keys.androidWatchRSSIThreshold) == nil {
            defaults.set(-68, forKey: Keys.androidWatchRSSIThreshold)
        }

        self.keepMacAwake = defaults.bool(forKey: Keys.keepMacAwake)
        self.launchAtLogin = LaunchAtLoginManager.isEnabled
        self.autoLockIdleMinutes = defaults.integer(forKey: Keys.autoLockIdleMinutes)
        self.appleWatchTapUnlock = defaults.bool(forKey: Keys.appleWatchTapUnlock)
        self.androidWatchTapUnlock = defaults.bool(forKey: Keys.androidWatchTapUnlock)

        if let rawSecondary = defaults.string(forKey: Keys.secondaryDisplayMode),
           let mode = SecondaryDisplayMode(rawValue: rawSecondary) {
            self.secondaryDisplayMode = mode
        } else if defaults.object(forKey: Keys.blackoutSecondaryScreens) != nil {
            self.secondaryDisplayMode = defaults.bool(forKey: Keys.blackoutSecondaryScreens) ? .blackOut : .showAsIs
        } else {
            self.secondaryDisplayMode = .blackOut
        }

        if let rawLook = defaults.string(forKey: Keys.wardLook),
           let look = WardLook(rawValue: rawLook) {
            self.wardLook = look
        } else {
            self.wardLook = .clearGlass
        }

        self.clearGlassOnLowBattery = defaults.bool(forKey: Keys.clearGlassOnLowBattery)
        self.lowBatteryThreshold = max(10, min(25, defaults.integer(forKey: Keys.lowBatteryThreshold)))

        if let rawPack = defaults.string(forKey: Keys.reactionPack),
           let pack = ReactionPack(rawValue: rawPack) {
            self.reactionPack = pack
        } else {
            self.reactionPack = .silentProfessional
        }

        self.customReactionImagePath = defaults.string(forKey: Keys.customReactionImagePath) ?? ""
        self.customReactionSoundPath = defaults.string(forKey: Keys.customReactionSoundPath) ?? ""
        let cooldown = defaults.double(forKey: Keys.reactionCooldownSeconds)
        self.reactionCooldownSeconds = cooldown > 0 ? cooldown : 3.0

        self.intruderPhotoEnabled = defaults.bool(forKey: Keys.intruderPhotoEnabled)
        self.showIntruderPhotoNotice = defaults.bool(forKey: Keys.showIntruderPhotoNotice)
        self.intruderPhotoRetentionDays = defaults.integer(forKey: Keys.intruderPhotoRetentionDays)

        if let rawTheme = defaults.string(forKey: Keys.appTheme),
           let theme = AppTheme(rawValue: rawTheme) {
            self.appTheme = theme
        } else {
            self.appTheme = .system
        }

        if let rawAccent = defaults.string(forKey: Keys.appAccent),
           let accent = AppAccent(rawValue: rawAccent) {
            self.appAccent = accent
        } else {
            self.appAccent = .blue
        }

        self.emergencyExitEnabled = defaults.bool(forKey: Keys.emergencyExitEnabled)
        self.safeScrollEnabled = defaults.bool(forKey: Keys.safeScrollEnabled)
        self.privacyMaskEnabled = defaults.bool(forKey: Keys.privacyMaskEnabled)
        self.privacyMaskedApps = defaults.stringArray(forKey: Keys.privacyMaskedApps) ?? ["1Password", "Messages", "Mail", "Slack"]
        self.customLockBanner = defaults.string(forKey: Keys.customLockBanner) ?? ""
        self.showAgentStatusHUD = defaults.bool(forKey: Keys.showAgentStatusHUD)
        self.notifyOnAgentFinish = defaults.bool(forKey: Keys.notifyOnAgentFinish)
        self.allowSleepAfterAgentFinish = defaults.bool(forKey: Keys.allowSleepAfterAgentFinish)
        self.powerUnplugAlertEnabled = defaults.bool(forKey: Keys.powerUnplugAlertEnabled)
        self.hasPreviouslyGrantedPermissions = defaults.bool(forKey: Keys.hasPreviouslyGrantedPermissions)
        self.pairedAndroidWatchUUID = defaults.string(forKey: Keys.pairedAndroidWatchUUID) ?? ""
        self.pairedAndroidWatchName = defaults.string(forKey: Keys.pairedAndroidWatchName) ?? ""
        let rssi = defaults.integer(forKey: Keys.androidWatchRSSIThreshold)
        self.androidWatchRSSIThreshold = rssi < 0 ? rssi : -68

        if let data = defaults.data(forKey: Keys.activateHotkey),
           let combo = try? JSONDecoder().decode(HotkeyCombo.self, from: data) {
            self.activateHotkey = combo
        } else {
            self.activateHotkey = HotkeyCombo.activate
        }

        if let data = defaults.data(forKey: Keys.unlockHotkey),
           let combo = try? JSONDecoder().decode(HotkeyCombo.self, from: data) {
            self.unlockHotkey = combo
        } else {
            self.unlockHotkey = HotkeyCombo.unlock
        }

        if let data = defaults.data(forKey: Keys.emergencyExitHotkey),
           let combo = try? JSONDecoder().decode(HotkeyCombo.self, from: data) {
            self.emergencyExitHotkey = combo
        } else {
            self.emergencyExitHotkey = HotkeyCombo.emergencyExitDefault
        }
    }

    func resetAll() {
        keepMacAwake = true
        launchAtLogin = false
        autoLockIdleMinutes = 0
        appleWatchTapUnlock = false
        androidWatchTapUnlock = false
        secondaryDisplayMode = .blackOut
        wardLook = .clearGlass
        clearGlassOnLowBattery = true
        lowBatteryThreshold = 15
        reactionPack = .silentProfessional
        customReactionImagePath = ""
        customReactionSoundPath = ""
        reactionCooldownSeconds = 3.0
        intruderPhotoEnabled = false
        showIntruderPhotoNotice = true
        intruderPhotoRetentionDays = 30
        appTheme = .system
        appAccent = .blue
        safeScrollEnabled = false
        privacyMaskEnabled = true
        privacyMaskedApps = ["1Password", "Messages", "Mail", "Slack"]
        customLockBanner = ""
        showAgentStatusHUD = true
        notifyOnAgentFinish = true
        allowSleepAfterAgentFinish = false
        powerUnplugAlertEnabled = false
        emergencyExitEnabled = false
        activateHotkey = HotkeyCombo.activate
        unlockHotkey = HotkeyCombo.unlock
        emergencyExitHotkey = HotkeyCombo.emergencyExitDefault
    }
}
