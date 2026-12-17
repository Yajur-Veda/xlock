<p align="center">
  <img src="docs/assets/icon-512.png" width="110" alt="X Lock App Icon" />
</p>

# X Lock

**Watch your AI work. Touch nothing.**

[![Release](https://img.shields.io/github/v/release/shubhransh-gupta/xlock?style=flat-square&label=download)](https://github.com/shubhransh-gupta/xlock/releases/latest)
[![Homebrew](https://img.shields.io/badge/homebrew-cask-orange?style=flat-square)](https://github.com/shubhransh-gupta/homebrew-tap)
[![Platform](https://img.shields.io/badge/platform-macOS%20Sonoma%2014+-lightgrey.svg?style=flat-square)](https://github.com/shubhransh-gupta/xlock)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg?style=flat-square)](LICENSE)

🌐 **Website:** [shubhransh-gupta.github.io/xlock](https://shubhransh-gupta.github.io/xlock)

X Lock (formerly MirrorLock) is a free, open-source native macOS menu bar app for **botsitting** — leaving your AI coding agents (Claude Code, Cursor, Copilot, Codex, etc.) running while you step away. It shields your desktop behind **Clear Glass** (zero Screen Recording needed) or **Live Glass** and hard-locks keyboard, mouse, and trackpad at the macOS event-tap level. Your screen stays visible so you can watch the agent work, while nothing can be touched. Unlock instantly with Touch ID, Apple Watch, Android Watch, or your password.

---

## ⚡ Quick Install

### Homebrew (Recommended)

```bash
brew tap shubhransh-gupta/tap
brew install --cask xlock
```

Or in a single command:

```bash
brew install --cask shubhransh-gupta/tap/xlock
```

### One-line curl installer

```bash
curl -fsSL https://raw.githubusercontent.com/shubhransh-gupta/xlock/main/scripts/install.sh | bash
```

Or download the `.pkg` or `.zip` directly from [Releases](https://github.com/shubhransh-gupta/xlock/releases/latest).

---

## ✨ Features

- 🪟 **Clear Glass (Default) & Live Glass** — Clear Glass keeps your live desktop visible with **no Screen Recording permission needed**. Optionally switch to Live Glass (ScreenCaptureKit) with automatic low-battery fallback to Clear Glass (10–25% configurable).
- 🔒 **Hard Input Lock** — Hard-blocks keyboard, mouse, trackpad, scrolling, Mission Control/Spaces gestures, and media keys via low-level `CGEventTap`.
- ⌚ **Touch ID, Apple Watch & Android Watch Unlock** — Unlock with Touch ID, double-press your Apple Watch side button, use optional Tap-to-Unlock, or enter your Mac password.
- 🧙 **Intruder Reactions & Custom Packs** — Choose **Silent Professional**, **Wizard**, **Grumpy Old Man**, or **Custom** (your own image & sound) with configurable cooldown.
- 📸 **Intruder Photo (Optional)** — Optionally photograph failed Touch ID or password attempts locally on your Mac. Includes Test Photo, Finder/Export, auto-delete retention (7/30/90 days), and post-unlock alert.
- ☕ **Keeps Your Mac Awake** — Holds an IOKit power assertion while locked so the display and system never idle-sleep.
- ⏱️ **Auto-Lock When Idle** — Automatically locks after 1–30 minutes of inactivity, preceded by a 10-second cancelable countdown HUD.
- 🖥️ **Multi-Display Aware** — Black out secondary monitors or show `"Input locked"` on Clear Glass across every display. Unplugging a monitor never unlocks your Mac.
- 🎨 **Themes & Accent Colors** — Match System, Light, or Dark theme with Teal, Blue, Violet, or Graphite accents.
- 🛡️ **Private by Design** — App Sandbox with **zero network entitlements** (verifiable via `codesign -d --entitlements :- /Applications/XLock.app`). No accounts, no analytics, MIT licensed.

---

## 📄 License

X Lock is released under the MIT License. See [LICENSE](LICENSE) for details.
