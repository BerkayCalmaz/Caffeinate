<p align="center">
  <img src="docs/icon.png" width="128" alt="Caffeinate icon">
</p>

<h1 align="center">Caffeinate</h1>

<p align="center">
  A small menu bar app that keeps your Mac awake.<br>
  A friendly front end for the <code>caffeinate</code> command that ships with macOS.
</p>

<p align="center">
  <img src="docs/awake-light.png" width="292" alt="Awake, light mode">
  &nbsp;&nbsp;
  <img src="docs/sleeping-dark.png" width="292" alt="Sleeping, dark mode">
</p>

## Features

- **One-click durations:** 15 min, 30 min, 1, 2, 4, 8 or 12 hours, or until you stop it.
- **Right-click the cup** to start or stop with your last duration, without opening the panel.
- **Countdown in the menu bar** (optional), updated once a minute.
- **Keep screen on.** Turn it off to let the display sleep while the Mac itself stays awake.
- **Open at login.**
- **Start from a script:** `open -a Caffeinate --args --keep-awake-seconds 5400` starts a 90-minute session on launch.

## How it works

Caffeinate doesn't touch power management itself. When you start a session it launches Apple's
`/usr/bin/caffeinate` as a child process and lets macOS do the work:

```
/usr/bin/caffeinate -dims -w <app pid> -t <seconds>
```

| Flag | Meaning |
| --- | --- |
| `-d` | Prevent the display from sleeping (dropped when *Keep screen on* is off) |
| `-i` | Prevent idle sleep |
| `-m` | Prevent the disk from idle-sleeping |
| `-s` | Prevent system sleep while on AC power |
| `-w <pid>` | Exit when the app exits, so quitting or a crash never leaves your Mac stuck awake |
| `-t <seconds>` | Exit after the chosen duration (left out for "until you stop it") |

The app watches the child process: when it exits, the cup goes back to sleep. After the Mac wakes
from sleep, or when you flip *Keep screen on*, the app relaunches `caffeinate` with the time left
until the original end time.

It's built to sit idle at no cost. Nothing polls in the background: the menu bar countdown is
one timer per minute, and the cup animations are Core Animation layers with capped frame rates
that only exist while the panel is open.

## Requirements

- macOS 14 Sonoma or later. Tested on Apple Silicon; the build also includes an Intel slice, untested.
- Xcode Command Line Tools to build (`xcode-select --install`)

## Build and install

Clone the repository, then:

```sh
./build.sh
ditto build/Caffeinate.app /Applications/Caffeinate.app
open /Applications/Caffeinate.app
```

`build.sh` compiles a universal binary with `swiftc` (no Xcode project needed), renders the app icon,
and ad-hoc signs the bundle. Because you built it yourself, Gatekeeper doesn't quarantine it.

To update, quit Caffeinate, rebuild and run the `ditto` line again.

## Project layout

```
Sources/App/CaffeinateApp.swift     entry point and menu bar item
Sources/Shared/AwakeSession.swift   session state and the caffeinate child process
Sources/Shared/PopoverView.swift    the panel
Sources/Shared/CupView.swift        the cup illustration
Sources/Shared/AmbientLayers.swift  steam, "zz" and countdown bar animations (Core Animation)
Tools/RenderArtwork.swift           renders the app icon and the screenshots above
```

`build/render-artwork preview <folder>` re-renders the screenshots in light and dark mode.

## License

[MIT](LICENSE)
