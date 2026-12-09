<div align="center">
  <img src="assets/logo.svg" alt="ClearBar Logo" width="112" height="112" />
  <h1>ClearBar</h1>
  <p><strong>A lightweight geometry-based menu bar hider for macOS 15.</strong></p>
  <p>macOS 15+ · Zero Screen Recording · Zero Accessibility · Zero Full Disk Access · MIT</p>
</div>

## What this version is

This is the macOS 15 compatibility edition of ClearBar. The [original implementation](https://github.com/limingming66/clear-bar) was written for macOS 26/27's native menu bar allow-list (`group.com.apple.controlcenter` and `MenuBarAgent`). macOS 15 does not contain that backend, so this edition replaces it with a different, older-compatible mechanism:

1. ClearBar creates a thin separator status item.
2. You Command-drag that separator once. Icons to its left form the hidden zone; icons to its right remain visible.
3. When Clean Mode is enabled, the separator expands to roughly twice the width of the widest attached display, physically pushing everything to its left off-screen.
4. When Clean Mode is disabled, the separator shrinks again and macOS reflows the hidden icons into view.

This is a geometric hiding technique. It does not inspect, terminate, inject into, or modify other applications.

## Features

- **Click or shortcut control** — Left-click the menu bar icon or use the editable `⌃⌥H` default shortcut to hide and restore the hidden zone.
- **Quick Peek** — Temporarily reveal the hidden zone and automatically hide it again after 15s, 30s, 60s, or when you choose to hide it manually.
- **Multi-display safe** — The hidden separator length is computed from the widest attached screen and recomputed after display changes.
- **Spotlight Actions** — Toggle Clean Mode or trigger Quick Peek through App Intents / Spotlight when the installed build is visible to the system.
- **Native polish** — Auto / Light / Dark appearance and English / 简体中文 interface switching.
- **Launch at Login** — Optional, managed through `SMAppService` and visible in System Settings.
- **Update Check** — Manually checks GitHub Releases only when requested; it never downloads or installs anything by itself.

## Important limitation

macOS 15 has no public or private system-wide per-app switch for third-party menu bar icons. Consequently, this edition **cannot toggle one arbitrary app's icon independently**. Hidden-zone membership is positional:

- left of the ClearBar separator = hidden by Clean Mode
- right of the separator = always visible

Keep ClearBar itself and must-see icons on the right side. Newly launched apps often appear on the left and therefore join the hidden zone automatically.

## Install & Build

**Requirements:** macOS 15.0+ and Xcode 16+.

```bash
make run      # Build build/ClearBarDev.app and launch it
make build    # Build the Debug bundle
make release  # Clean Release build + build/ClearBar.zip
make clean    # Remove build artifacts
```

The app is sandboxed. Local builds are signed ad hoc, so macOS may require the usual right-click → Open step when launching a copied Release build for the first time.

## One-time setup

1. Launch ClearBar and leave Clean Mode off.
2. Find the thin vertical separator next to the ClearBar menu bar icon.
3. Hold `⌘` and drag that separator.
4. Put icons you want hidden on the separator's left. Keep ClearBar and icons you always need on its right.
5. Left-click the ClearBar menu bar icon, press your shortcut (`⌃⌥H` by default), or click **Hide** in the panel.

If the separator is ever arranged incorrectly, reopening ClearBar restores the hidden icons immediately and the app explains how to correct the arrangement.

Right-click the ClearBar menu bar icon whenever you need Quick Peek, settings, or update controls.

To customize the shortcut, open **Settings → Shortcuts & Peek**, click the shortcut keycap, press the new combination, or use the reset button to restore `⌃⌥H`. Escape cancels recording. If macOS or another app already reserves a combination, ClearBar keeps the previous working shortcut and explains the failure.

## Privacy & permissions

- **Full Disk Access:** not required
- **Accessibility:** not required
- **Screen Recording:** not required
- **Input Monitoring:** not required
- **Background daemon/helper:** none
- **Sandbox:** enabled
- **Network:** only outbound HTTPS when you manually click **Check for Updates**

The global shortcut uses Carbon's `RegisterEventHotKey`, which does not require Accessibility or Input Monitoring permission.

## Failure behavior

The hiding state is fail-open. If ClearBar quits or crashes, its separator disappears from the menu bar and macOS automatically brings the hidden icons back. ClearBar also shrinks the separator during normal termination before exiting.

## Credits & references

- **[limingming66/clear-bar](https://github.com/limingming66/clear-bar)** — Marco Lee's original ClearBar, built on macOS 26/27's native menu bar backend. This repository is the macOS 15 adaptation of that project.
- **[Hidden Bar](https://github.com/consolelabs/hidden)** — the classic open-source implementation of the expanding-separator hiding technique that this edition's geometric mechanism relies on.

## Author

Original project by Marco Lee ([@limingming66](https://github.com/limingming66)), adapted for macOS 15 by [@EgoSay](https://github.com/EgoSay)

## License

[MIT](LICENSE)
