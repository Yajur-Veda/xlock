import AppKit

@MainActor
final class IntruderAlert {
    private var lastTriggered: TimeInterval = 0
    private var flashWindow: NSWindow?

    func trigger(
        on screen: NSScreen?,
        pack: ReactionPack,
        cooldown: TimeInterval,
        customSoundPath: String
    ) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastTriggered > cooldown else { return }
        lastTriggered = now

        playAlertSound(pack: pack, customSoundPath: customSoundPath)
        flashBorder(on: screen)
    }

    private func playAlertSound(pack: ReactionPack, customSoundPath: String) {
        switch pack {
        case .silentProfessional:
            NSSound(named: "Tink")?.play()
        case .wizard:
            NSSound(named: "Hero")?.play()
        case .grumpyOldMan:
            NSSound(named: "Basso")?.play()
        case .custom:
            if !customSoundPath.isEmpty,
               FileManager.default.fileExists(atPath: customSoundPath),
               let custom = NSSound(contentsOfFile: customSoundPath, byReference: true) {
                custom.play()
            } else {
                NSSound(named: "Funk")?.play()
            }
        }
    }

    private func flashBorder(on screen: NSScreen?) {
        let frame = screen?.frame ?? NSScreen.main?.frame ?? .zero

        let window = NSWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) + 1)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let borderView = NSView(frame: NSRect(origin: .zero, size: frame.size))
        borderView.wantsLayer = true
        borderView.layer?.borderWidth = 8
        borderView.layer?.borderColor = NSColor.systemRed.cgColor
        borderView.layer?.backgroundColor = NSColor.clear.cgColor
        window.contentView = borderView
        window.makeKeyAndOrderFront(nil)

        flashWindow = window

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.4
            borderView.animator().alphaValue = 0.3
        } completionHandler: { [weak self] in
            window.close()
            Task { @MainActor in self?.flashWindow = nil }
        }
    }
}
