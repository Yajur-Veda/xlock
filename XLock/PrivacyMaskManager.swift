import AppKit
import CoreGraphics

@MainActor
final class PrivacyMaskManager {
    static let shared = PrivacyMaskManager()

    private var maskWindows: [NSWindow] = []
    private var refreshTimer: Timer?

    private init() {}

    func startMasking(appNames: [String]) {
        stopMasking()
        guard !appNames.isEmpty else { return }

        updateMasks(appNames: appNames)
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateMasks(appNames: Preferences.shared.privacyMaskedApps)
            }
        }
    }

    func stopMasking() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        for w in maskWindows { w.close() }
        maskWindows.removeAll()
    }

    private func updateMasks(appNames: [String]) {
        for w in maskWindows { w.close() }
        maskWindows.removeAll()

        let normalizedTargets = appNames
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
        guard !normalizedTargets.isEmpty else { return }

        let windowList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] ?? []

        let primaryHeight = NSScreen.screens.first?.frame.height ?? NSScreen.main?.frame.height ?? 0
        let shieldLevel = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) + 1)

        for info in windowList {
            guard let ownerName = info[kCGWindowOwnerName as String] as? String,
                  let layer = info[kCGWindowLayer as String] as? Int,
                  layer == 0,
                  let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let cgRect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  cgRect.width > 40, cgRect.height > 40 else {
                continue
            }

            let ownerLower = ownerName.lowercased()
            let matches = normalizedTargets.contains { ownerLower.contains($0) }
            guard matches else { continue }

            let cocoaY = primaryHeight - cgRect.origin.y - cgRect.size.height
            let frame = NSRect(x: cgRect.origin.x, y: cocoaY, width: cgRect.size.width, height: cgRect.size.height)

            let win = NSWindow(
                contentRect: frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            win.isReleasedWhenClosed = false
            win.level = shieldLevel
            win.isOpaque = false
            win.backgroundColor = .clear
            win.hasShadow = false
            win.ignoresMouseEvents = true
            win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

            let blur = NSVisualEffectView(frame: NSRect(origin: .zero, size: frame.size))
            blur.material = .hudWindow
            blur.blendingMode = .behindWindow
            blur.state = .active
            blur.wantsLayer = true
            blur.layer?.cornerRadius = 10
            blur.layer?.masksToBounds = true

            let badge = NSTextField(labelWithString: "🔒 \(ownerName) masked by X Lock")
            badge.font = .systemFont(ofSize: 12, weight: .semibold)
            badge.textColor = NSColor.white.withAlphaComponent(0.85)
            badge.alignment = .center
            badge.frame = NSRect(x: 16, y: (frame.height - 20) / 2, width: max(120, frame.width - 32), height: 20)
            blur.addSubview(badge)

            win.contentView = blur
            win.makeKeyAndOrderFront(nil)
            maskWindows.append(win)
        }
    }
}
