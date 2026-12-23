<div align="center">
  <img src="assets/logo.svg" alt="ClearBar Logo" width="112" height="112" />
  <h1>ClearBar</h1>
  <p><strong>Click once to collapse the icons left of a divider. Click again to restore them.</strong></p>
  <p>macOS 15+ · No Screen Recording, Accessibility, Input Monitoring or Full Disk Access · MIT</p>
</div>

## Setup

1. Put `ClearBar.app` in **/Applications** and launch it. For macOS 27, use the system Applications folder so macOS can keep the restore button visible.
2. Hold **⌘** and drag menu bar icons to either side of the thin vertical divider. Keep ClearBar and the icons you need on its right. Keep all icons from one application together.
3. Click the ClearBar icon or the divider to collapse. Click the chevron to restore. The default shortcut is **⌃⌥H**.
4. On macOS 27, if a file picker opens, select **com.apple.MenuBar.plist** in the folder it shows. Only the saved icon order is read. Cancel to keep the bar expanded. macOS can take several seconds to save a new position. Click again to cancel a pending hide.

If the picker opens elsewhere, press **⇧⌘G** in the picker and enter:

```text
~/Library/Group Containers/com.apple.MenuBar/Library/Preferences/com.apple.MenuBar.plist
```

Right-click or Option-click ClearBar for Quick Peek, settings and Quit. Quick Peek temporarily shows hidden icons for 15, 30 or 60 seconds, or until you hide them again. Settings include launch at login, shortcut recording, appearance, English and 简体中文. App Intents can toggle or peek after setup.

## What happens to the icons

- **macOS 15–26** uses the classic expanding separator. Its length follows the widest attached screen. No icon-order file is needed.
- **macOS 27, single notched screen** can use the system overflow menu without file access when the whole area beside the notch is too narrow for the divider. The divider itself must overflow, otherwise a wide blank item would remain on screen.
- **macOS 27, multiple displays or uncertain space** keeps the divider at 8 points plus system padding. ClearBar reads the positions that macOS saved in `TrailingItemPreferredPositions` and temporarily asks macOS to keep the other applications visible. ClearBar creates no extra spacer. It never edits that file or changes any application's “Allow in the Menu Bar” setting.

The last path uses an **undocumented** macOS interface, `MenuBarClientCore`. It is loaded at runtime and is unsuitable for an App Store build. Apple may change it or the saved position format. If a request fails, ClearBar releases its restriction and keeps the menu bar expanded. Reopening ClearBar, Quick Peek and quitting also release the restriction.

### Hovering on macOS 27

ClearBar checks for a pointer over the icons being hidden or a possible tooltip before collapsing. If it detects either, the hourglass appears while it waits for the pointer to leave and the tip to fade. Click again to cancel. After five seconds of waiting ClearBar leaves the icons visible. A normal click on ClearBar has no added timer.

With saved icon order, ClearBar can also match a detached tip to an app being hidden. During the first three seconds after collapse it restores the icons if the same suspected tooltip appears in two consecutive checks. Without saved order the check only covers the pointer and nearby tips before collapse. Tooltip detection uses window geometry and a layer observed on macOS 27. It can miss a tip or mistake another floating window for one.

If a tooltip stays on screen, right-click ClearBar for the suspected app name when available. Briefly hover over the original icon, then move off the bar. [Michigan IT documents this workaround](https://teamdynamix.umich.edu/TDClient/30/Portal/KB/PrintArticle?ID=16024). Restoring the icon cannot force another process to close a tooltip. ClearBar does not add hover text to its own buttons or settings.

### macOS 27 limits

- Hiding applies to an application as a whole. If one of its saved icons is on the right, ClearBar keeps that application visible. System modules are excluded from the hide list.
- The system can still suppress some extras (for example Focus, Now Playing and Live Activities) and helpers launched from outside `/Applications`, even when allowed. Clock clicks may be unavailable while the restriction is active. Expand ClearBar to restore normal behavior. See the [compatibility notes from Hidden Bar](https://github.com/consolelabs/hidden/blob/develop/docs/macos27-known-limits.md).
- The saved order can lag behind a drag or a newly launched application. ClearBar waits up to 20 seconds for missing positions and rechecks recent changes after hiding. If an icon is on the wrong side, expand, ⌘-drag it, let macOS save the order and click again. Avoid running more than one menu bar hider at once.

## Privacy

- App Sandbox is enabled. No helper daemon, synthetic input, screenshots, or privileged system access.
- The macOS 27 hover check uses the current pointer position and on-screen window metadata (process and window IDs, layer, bounds and opacity) locally. It does not inspect titles or tooltip text, save the snapshots, or monitor mouse events in the background.
- The file picker grants read-only access to the file you select. ClearBar accepts only the menu bar order file at the exact path above. A local [read-only bookmark](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox) remembers access. Use **Settings → Forget Icon Order File Access** to remove it. If macOS invalidates the bookmark, select the file again.
- On the per-application path, running bundle identifiers and menu bar order are processed locally. The only network feature is a manual GitHub release check. It does not install updates.

## Build

Use Xcode 16+ with a macOS 15 or newer SDK.

```bash
make test     # Layout, saved order, hover timing and window classification
make build    # build/ClearBarDev.app
make run      # Launch the debug bundle from build/
make release  # build/ClearBar.app and build/ClearBar.zip
```

For a macOS 27 test that needs the per-application path, copy the built app to `/Applications` before launching. Running that path from a build folder is intentionally blocked to keep the restore control available. Local builds are ad hoc signed unless you supply signing settings.

## Credits

[Marco Lee's ClearBar](https://github.com/limingming66/clear-bar) was adapted by [@EgoSay](https://github.com/EgoSay). [Hidden Bar](https://github.com/consolelabs/hidden), [Blinds](https://github.com/massimodascola/blinds) and [JustHide](https://github.com/benjustjammin/justhide) document the menu bar behaviors and compatibility limits behind these approaches.

[MIT license](LICENSE)
