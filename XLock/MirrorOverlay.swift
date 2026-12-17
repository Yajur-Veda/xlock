import AppKit

@MainActor
final class MirrorOverlay {
    let window: NSWindow
    let imageView: NSImageView
    let dimLayer: CALayer

    private let eyePill: NSView
    private let reactionCard: NSView
    private let reactionImageView: NSImageView
    private let reactionEmojiLabel: NSTextField
    private let reactionTitleLabel: NSTextField
    private let hintPill: NSView
    private let hintLabel: NSTextField
    private let photoNoticePill: NSView
    private let bannerPill: NSView
    private let bannerLabel: NSTextField
    private let agentStatusPill: NSView
    private let agentStatusLabel: NSTextField

    private var hideEyeTask: DispatchWorkItem?
    private var hideReactionTask: DispatchWorkItem?

    init(
        screenFrame: NSRect,
        wardLook: WardLook,
        unlockShortcutText: String,
        showPhotoNotice: Bool,
        bannerMessage: String = "",
        showAgentStatus: Bool = false,
        isSecondary: Bool = false
    ) {
        let window = NSWindow(
            contentRect: screenFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]

        let container = NSView(frame: NSRect(origin: .zero, size: screenFrame.size))
        container.wantsLayer = true

        let imageView = NSImageView(frame: container.bounds)
        imageView.imageScaling = .scaleAxesIndependently
        imageView.autoresizingMask = [.width, .height]
        container.addSubview(imageView)

        let dimLayer = CALayer()
        dimLayer.frame = container.bounds
        dimLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        container.layer?.addSublayer(dimLayer)

        let eyePill = MirrorOverlay.makeEyePill(in: container)
        let (reactionCard, reactionImageView, reactionEmojiLabel, reactionTitleLabel) =
            MirrorOverlay.makeReactionCard(in: container)
        let (hintPill, hintLabel) = MirrorOverlay.makeHintPill(
            in: container,
            text: isSecondary ? "Input locked" : "Input locked · Press \(unlockShortcutText) to unlock"
        )
        let photoNoticePill = MirrorOverlay.makePhotoNoticePill(in: container)
        photoNoticePill.isHidden = isSecondary || !showPhotoNotice

        let (bannerPill, bannerLabel) = MirrorOverlay.makeBannerPill(in: container, text: bannerMessage)
        bannerPill.isHidden = isSecondary || bannerMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        let (agentStatusPill, agentStatusLabel) = MirrorOverlay.makeAgentStatusPill(in: container)
        agentStatusPill.isHidden = isSecondary || !showAgentStatus

        if !isSecondary {
            MirrorOverlay.addCornerBrandMark(in: container)
        }

        window.contentView = container
        self.window = window
        self.imageView = imageView
        self.dimLayer = dimLayer
        self.eyePill = eyePill
        self.reactionCard = reactionCard
        self.reactionImageView = reactionImageView
        self.reactionEmojiLabel = reactionEmojiLabel
        self.reactionTitleLabel = reactionTitleLabel
        self.hintPill = hintPill
        self.hintLabel = hintLabel
        self.photoNoticePill = photoNoticePill
        self.bannerPill = bannerPill
        self.bannerLabel = bannerLabel
        self.agentStatusPill = agentStatusPill
        self.agentStatusLabel = agentStatusLabel

        applyWardLook(wardLook)
        window.makeKeyAndOrderFront(nil)
    }

    func applyWardLook(_ look: WardLook) {
        switch look {
        case .clearGlass:
            window.isOpaque = false
            window.backgroundColor = .clear
            imageView.isHidden = true
            imageView.image = nil
            dimLayer.backgroundColor = NSColor.black.withAlphaComponent(0.14).cgColor
        case .liveGlass:
            window.isOpaque = true
            window.backgroundColor = .black
            imageView.isHidden = false
            dimLayer.backgroundColor = NSColor.black.withAlphaComponent(0.24).cgColor
        }
    }

    func updateUnlockHint(_ unlockShortcutText: String) {
        hintLabel.stringValue = "Input locked · Press \(unlockShortcutText) to unlock"
    }

    func updateAgentStatus(_ text: String) {
        agentStatusLabel.stringValue = text
    }

    func flashUnlockHint() {
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            hintPill.animator().alphaValue = 1.0
        } completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.35
                    self?.hintPill.animator().alphaValue = 0.72
                }
            }
        }
    }

    /// Reveals the eye or character reaction when someone tries to interact while locked.
    func showIntrusionReaction(pack: ReactionPack, customImagePath: String) {
        switch pack {
        case .silentProfessional:
            showEyePill()
        case .wizard:
            showReactionCard(emoji: "🧙‍♂️", title: "You shall not pass!", imagePath: nil)
        case .grumpyOldMan:
            showReactionCard(emoji: "😤", title: "Hands off the keyboard!", imagePath: nil)
        case .custom:
            showReactionCard(emoji: "🛡️", title: "Input Locked", imagePath: customImagePath)
        }
    }

    private func showEyePill() {
        hideEyeTask?.cancel()
        eyePill.layer?.removeAnimation(forKey: "eyeFlash")
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            eyePill.animator().alphaValue = 0.92
        }

        let flash = CABasicAnimation(keyPath: "backgroundColor")
        flash.fromValue = NSColor.black.withAlphaComponent(0.65).cgColor
        flash.toValue = NSColor.systemRed.withAlphaComponent(0.75).cgColor
        flash.duration = 0.3
        flash.autoreverses = true
        eyePill.layer?.add(flash, forKey: "eyeFlash")

        let hide = DispatchWorkItem { [weak self] in
            guard let self else { return }
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.4
                self.eyePill.animator().alphaValue = 0
            }
        }
        hideEyeTask = hide
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: hide)
    }

    private func showReactionCard(emoji: String, title: String, imagePath: String?) {
        hideReactionTask?.cancel()

        if let path = imagePath, !path.isEmpty, let img = NSImage(contentsOfFile: path) {
            reactionImageView.image = img
            reactionImageView.isHidden = false
            reactionEmojiLabel.isHidden = true
        } else {
            reactionImageView.isHidden = true
            reactionEmojiLabel.isHidden = false
            reactionEmojiLabel.stringValue = emoji
        }
        reactionTitleLabel.stringValue = title

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            reactionCard.animator().alphaValue = 0.96
        }

        let hide = DispatchWorkItem { [weak self] in
            guard let self else { return }
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.35
                self.reactionCard.animator().alphaValue = 0
            }
        }
        hideReactionTask = hide
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6, execute: hide)
    }

    // MARK: - Subviews

    private static func makeEyePill(in container: NSView) -> NSView {
        let pillSize: CGFloat = 52
        let pill = NSView(frame: CGRect(
            x: (container.bounds.width - pillSize) / 2,
            y: container.bounds.height - 96,
            width: pillSize,
            height: pillSize
        ))
        pill.wantsLayer = true
        pill.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.68).cgColor
        pill.layer?.cornerRadius = 14
        pill.layer?.borderWidth = 1
        pill.layer?.borderColor = NSColor.white.withAlphaComponent(0.22).cgColor
        pill.autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin]
        pill.alphaValue = 0

        let config = NSImage.SymbolConfiguration(pointSize: 26, weight: .medium)
        if let symbol = NSImage(systemSymbolName: "eye.fill",
                                accessibilityDescription: "Watching")?
            .withSymbolConfiguration(config) {
            let iv = NSImageView(frame: CGRect(
                x: (pillSize - 28) / 2,
                y: (pillSize - 28) / 2,
                width: 28,
                height: 28
            ))
            iv.image = symbol
            iv.contentTintColor = .white
            pill.addSubview(iv)
        }

        container.addSubview(pill)
        return pill
    }

    private static func makeReactionCard(in container: NSView) -> (NSView, NSImageView, NSTextField, NSTextField) {
        let width: CGFloat = 280
        let height: CGFloat = 156
        let card = NSView(frame: CGRect(
            x: (container.bounds.width - width) / 2,
            y: (container.bounds.height - height) / 2,
            width: width,
            height: height
        ))
        card.wantsLayer = true
        card.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.82).cgColor
        card.layer?.cornerRadius = 20
        card.layer?.borderWidth = 1.5
        card.layer?.borderColor = NSColor.white.withAlphaComponent(0.2).cgColor
        card.autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin, .maxYMargin]
        card.alphaValue = 0

        let iv = NSImageView(frame: CGRect(x: (width - 76) / 2, y: 56, width: 76, height: 76))
        iv.imageScaling = .scaleProportionallyUpOrDown
        iv.wantsLayer = true
        iv.layer?.cornerRadius = 12
        iv.layer?.masksToBounds = true
        iv.isHidden = true
        card.addSubview(iv)

        let emojiLabel = NSTextField(labelWithString: "🧙‍♂️")
        emojiLabel.font = .systemFont(ofSize: 54)
        emojiLabel.alignment = .center
        emojiLabel.frame = CGRect(x: 16, y: 58, width: width - 32, height: 68)
        card.addSubview(emojiLabel)

        let titleLabel = NSTextField(labelWithString: "You shall not pass!")
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.alignment = .center
        titleLabel.frame = CGRect(x: 16, y: 20, width: width - 32, height: 24)
        card.addSubview(titleLabel)

        container.addSubview(card)
        return (card, iv, emojiLabel, titleLabel)
    }

    private static func makeHintPill(in container: NSView, text: String) -> (NSView, NSTextField) {
        let width: CGFloat = 310
        let height: CGFloat = 34
        let pill = NSView(frame: CGRect(
            x: (container.bounds.width - width) / 2,
            y: 28,
            width: width,
            height: height
        ))
        pill.wantsLayer = true
        pill.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.62).cgColor
        pill.layer?.cornerRadius = 17
        pill.layer?.borderWidth = 1
        pill.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
        pill.autoresizingMask = [.minXMargin, .maxXMargin, .maxYMargin]
        pill.alphaValue = 0.72

        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.textColor = NSColor.white.withAlphaComponent(0.92)
        label.alignment = .center
        label.frame = CGRect(x: 12, y: 8, width: width - 24, height: 18)
        pill.addSubview(label)

        container.addSubview(pill)
        return (pill, label)
    }

    private static func makePhotoNoticePill(in container: NSView) -> NSView {
        let width: CGFloat = 220
        let height: CGFloat = 24
        let pill = NSView(frame: CGRect(
            x: (container.bounds.width - width) / 2,
            y: 68,
            width: width,
            height: height
        ))
        pill.wantsLayer = true
        pill.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        pill.layer?.cornerRadius = 12
        pill.autoresizingMask = [.minXMargin, .maxXMargin, .maxYMargin]
        pill.alphaValue = 0.75

        let label = NSTextField(labelWithString: "Failed unlocks are photographed")
        label.font = .systemFont(ofSize: 11, weight: .regular)
        label.textColor = NSColor.white.withAlphaComponent(0.85)
        label.alignment = .center
        label.frame = CGRect(x: 8, y: 4, width: width - 16, height: 16)
        pill.addSubview(label)

        container.addSubview(pill)
        return pill
    }

    private static func makeBannerPill(in container: NSView, text: String) -> (NSView, NSTextField) {
        let width: CGFloat = min(560, max(280, CGFloat(text.count) * 8.5 + 48))
        let height: CGFloat = 38
        let pill = NSView(frame: CGRect(
            x: (container.bounds.width - width) / 2,
            y: container.bounds.height - 64,
            width: width,
            height: height
        ))
        pill.wantsLayer = true
        pill.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.75).cgColor
        pill.layer?.cornerRadius = 19
        pill.layer?.borderWidth = 1
        pill.layer?.borderColor = NSColor.white.withAlphaComponent(0.24).cgColor
        pill.autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin]

        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .white
        label.alignment = .center
        label.lineBreakMode = .byTruncatingTail
        label.frame = CGRect(x: 16, y: 9, width: width - 32, height: 20)
        pill.addSubview(label)

        container.addSubview(pill)
        return (pill, label)
    }

    private static func makeAgentStatusPill(in container: NSView) -> (NSView, NSTextField) {
        let width: CGFloat = 230
        let height: CGFloat = 28
        let pill = NSView(frame: CGRect(x: 18, y: 18, width: width, height: height))
        pill.wantsLayer = true
        pill.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.62).cgColor
        pill.layer?.cornerRadius = 14
        pill.layer?.borderWidth = 1
        pill.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
        pill.autoresizingMask = [.maxXMargin, .maxYMargin]

        let label = NSTextField(labelWithString: "Monitoring agents & builds…")
        label.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        label.textColor = NSColor.white.withAlphaComponent(0.88)
        label.alignment = .left
        label.lineBreakMode = .byTruncatingTail
        label.frame = CGRect(x: 12, y: 6, width: width - 24, height: 16)
        pill.addSubview(label)

        container.addSubview(pill)
        return (pill, label)
    }

    private static func addCornerBrandMark(in container: NSView) {
        let label = NSTextField(labelWithString: "X Lock")
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = NSColor.white.withAlphaComponent(0.45)
        label.alignment = .right
        label.frame = CGRect(
            x: container.bounds.width - 88,
            y: 18,
            width: 70,
            height: 16
        )
        label.autoresizingMask = [.minXMargin, .maxYMargin]
        container.addSubview(label)
    }
}
