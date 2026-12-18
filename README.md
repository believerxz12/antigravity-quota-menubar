# Antigravity Quota Bar

**English** · [简体中文](./README_CN.md)

A lightweight, native macOS menu bar app written in pure Swift (AppKit) that displays your real-time **Google Antigravity** model quotas (5-hour & weekly remaining percentages + reset countdowns) — and **automatically appears when Antigravity opens and hides when Antigravity quits**.

---

## Features

- **Auto Show / Hide with Antigravity**: Subscribes to macOS `NSWorkspace` launch/termination notifications for `com.google.antigravity`. When Antigravity is closed, the menu bar item is completely removed and all polling stops (zero CPU / network usage).
- **100% Official Data Source**: Queries the official `agy usage --json` CLI locally. No UI injection, no Electron remote debugging flags, no binary patching, no telemetry, and zero extra token consumption.
- **Native macOS Design (~230 KB)**: Pure Swift + AppKit (`LSUIElement`, no Dock icon), Retina vector progress ring, automatic Dark/Light mode adaptation, and native vibrancy dropdown cards with progress bars and reset countdowns.
- **Customizable**:
  - **Menu Bar Styles**: `Stacked 5h / 7d` (default, ultra-compact ~56pt width for MacBook Notch screens), `Stacked All Groups` (`G` on top, `C` on bottom), `Single-Line Wide` (`5h 93.6% · 7d 96.6%` for external monitors), `Minimal` (single `%`), or `Icon Only` (concentric double ring: outer = 5h, inner = 7d).
  - **Refresh Intervals**: `30s`, `60s` (default), `2m`, or Manual only.
  - **Login Auto-Start**: One-click toggle for the macOS user LaunchAgent.

---

## Prerequisites

- **macOS 13.0+** (Apple Silicon or Intel)
- **Google Antigravity Desktop** (`com.google.antigravity`)
- **Official Antigravity CLI (`agy`)**:
  ```bash
  curl -fsSL https://antigravity.google/cli/install.sh | bash
  ```
- **Xcode Command Line Tools** (only needed if building from source):
  ```bash
  xcode-select --install
  ```

---

## Quick Install (From Source)

```bash
git clone https://github.com/believerxz12/antigravity-quota-menubar.git
cd antigravity-quota-menubar
./install.sh
```

`install.sh` compiles the native binary, ad-hoc signs it, installs `~/Applications/AntigravityQuotaBar.app`, sets up a user LaunchAgent (`~/Library/LaunchAgents/com.local.antigravity-quota-bar.plist`), and starts it immediately.

---

## Uninstall

```bash
./uninstall.sh
```

Or manually:

```bash
launchctl bootout "gui/$(id -u)" ~/Library/LaunchAgents/com.local.antigravity-quota-bar.plist 2>/dev/null || true
rm -f ~/Library/LaunchAgents/com.local.antigravity-quota-bar.plist
rm -rf ~/Applications/AntigravityQuotaBar.app
```

---

## How It Works

1. Runs as a tiny background macOS accessory app (`LSUIElement = true`).
2. Listens to `NSWorkspace.didLaunchApplicationNotification` and `NSWorkspace.didTerminateApplicationNotification`.
3. Only while `Antigravity.app` (`com.google.antigravity`) is running:
   - Shows a color-coded vector progress ring (`>50%` green, `20–50%` orange, `≤20%` red, `0%` gray) in the top menu bar.
   - Polls `agy usage --json` on your selected interval and parses all model groups (e.g. Gemini Models, Claude and GPT models) with 5-hour and weekly buckets plus reset countdowns.
4. The moment Antigravity quits, removes the status bar item and invalidates all timers.

---

## Privacy & Security

- Zero external dependencies (Swift standard library + macOS AppKit/Foundation only).
- All quota reads go through the official `agy` CLI already authenticated on your Mac.
- No analytics, no cloud relays, and no modification of `Antigravity.app`.

---

## License

[MIT](./LICENSE)
