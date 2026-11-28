# RTK Gain Menubar

A small macOS menu bar app that shows your [rtk](https://github.com/rtk-ai/rtk) token savings (`rtk gain`) live.

> **Unofficial.** This project is not affiliated with or endorsed by the rtk project.

## Features

- Animated menu bar icon with your total tokens saved; it speeds up while rtk is saving tokens.
- Click the icon for a popover: savings percentage, trend sparkline, command count, input → output tokens.
- Pin the popover to keep it open (handy for screenshots).
- Settings window: start at login, refresh interval (1 s – 1 min), and an rtk installation check.

## Requirements

- macOS 13 or later (Apple silicon and Intel)
- [rtk](https://github.com/rtk-ai/rtk) installed (the app tells you if it can't find it)

## Install

1. Go to the [latest release](../../releases/latest) and download **RTKGainMenubar.dmg** (a `.zip` is also available).
2. Open the DMG and drag **RTK Gain Menubar** onto **Applications**. Keeping it in `/Applications` is needed for *Start at login* to work reliably.
3. Open the app from Applications. The first launch is blocked by macOS (see below).

### First launch: "Open Anyway"

The app is not notarized by Apple yet, so macOS Gatekeeper blocks the first launch with a message like *"RTK Gain Menubar" Not Opened*. It's a one-time step:

**macOS 15 Sequoia and later (including Tahoe)**

1. Double-click the app, then click **Done** in the warning dialog (don't move it to the Trash).
2. Open **System Settings → Privacy & Security**.
3. Scroll down to the **Security** section. You'll see *"RTK Gain Menubar" was blocked to protect your Mac*. Click **Open Anyway**.
4. Enter your password or Touch ID, then click **Open** in the confirmation dialog.

**macOS 13 Sonoma and 14**

Right-click (or Control-click) the app in Applications, choose **Open**, then click **Open** in the dialog.

**Terminal alternative**

```sh
xattr -dr com.apple.quarantine /Applications/RTKGainMenubar.app
```

After this the app opens normally. Look for the walking figure and the token count in your menu bar.

## Build from source

Requires the Xcode command line tools (`xcode-select --install`).

```sh
./build.sh
```

This compiles the app, ad-hoc signs it, and installs it to `~/Applications/RTKGainMenubar.app`. Run `./make-dmg.sh` afterwards to package it as a `.dmg`.

## Usage

- **Left-click** the menu bar icon: open the stats popover (pin icon keeps it open, gear opens Settings).
- **Right-click**: Settings… and Quit.

## License

No license has been chosen yet.
