# RTK Gain Menubar

A small macOS menu bar app that shows your [rtk](https://github.com/rtk-ai/rtk) token savings (`rtk gain`) live.

> **Unofficial.** This project is not affiliated with or endorsed by the rtk project.

## Features

- Animated menu bar icon with your total tokens saved; it speeds up while rtk is saving tokens.
- Click the icon for a popover: savings percentage, trend sparkline, command count, input → output tokens.
- Pin the popover to keep it open (handy for screenshots).
- Settings window: start at login, refresh interval (1 s – 1 min), and an rtk installation check.

## Requirements

- macOS 13 or later
- [rtk](https://github.com/rtk-ai/rtk) installed (the app tells you if it can't find it)

## Install

Download the latest `RTKGainMenubar.dmg` from [Releases](../../releases), open it, and drag **RTKGainMenubar.app** to **Applications** (needed for *Start at login* to work reliably). A `.zip` is available too.

The app is not notarized yet, so macOS will block the first launch. Either right-click the app → **Open**, or run:

```sh
xattr -dr com.apple.quarantine /Applications/RTKGainMenubar.app
```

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
