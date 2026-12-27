<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/icon-dark.png">
  <img src="docs/assets/icon-light.png" alt="MacClean icon: a rocket" width="128">
</picture>

# MacClean

A native macOS cleaner: find junk, leftovers and large files, and review everything before it goes.

![macOS 27](https://img.shields.io/badge/macOS-27-black) ![Apple silicon](https://img.shields.io/badge/Apple_silicon-arm64-black) ![Swift 6](https://img.shields.io/badge/Swift-6-orange) ![version 0.1.0](https://img.shields.io/badge/version-0.1.0-blue) ![MIT license](https://img.shields.io/badge/license-MIT-green)

[Features](#features) · [Install](#install) · [Safety](#safety-and-privacy) · [Português](README.pt-BR.md)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/home-dark.png">
  <img src="docs/assets/home-light.png" alt="Home channel showing the junk found, disk usage and the selected categories" width="800">
</picture>

</div>

Screenshots use demo data.

## Features

### Cleanup

- **System Junk:** app caches, logs, Xcode and developer caches, AI tool caches and git worktrees, incomplete downloads, installers and stale build folders.
- **Space Lens:** ring map of any folder or disk.
- **Large & Old Files:** filter by type, age and size.
- **Trash:** see what takes space and empty it.
- **Duplicates:** identical files and similar photos; one copy always stays.

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/system-junk-dark.png">
  <img src="docs/assets/system-junk-light.png" alt="System Junk channel listing app caches and logs" width="700">
</picture>
</p>

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/space-lens-dark.png">
  <img src="docs/assets/space-lens-light.png" alt="Space Lens channel with a ring map of folder sizes" width="700">
</picture>
</p>

### Applications

- **Uninstaller:** removes an app together with what it spread across `Library`.
- **App Leftovers:** files left by apps that are gone. Nothing is preselected.
- **App Updater:** checks Sparkle feeds, the App Store, Homebrew casks and Electron releases.
- **Login Items:** turn launch agents and daemons off and back on.

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/uninstaller-dark.png">
  <img src="docs/assets/uninstaller-light.png" alt="Uninstaller channel filtered to demo apps" width="700">
</picture>
</p>

### System

- **Mac Tune-Up:** DNS cache, Spotlight, Quick Look, fonts, local snapshots, memory and disk check, plus browsing data cleanup.
- **Disks:** clean and eject mounted disks.

### Menu bar

System monitor with component temperatures, apps using the most memory, quick cleanup, keep screen awake, screen cleaning, scheduled scan and alerts. Scheduled scan, automatic cleanup and alerts are off by default.

#### Temperatures

The panel shows the current temperature of each component, in your region's unit, and marks it as **Expected** or **Above expected**. It uses the hottest sensor of each one and hides a row with no reading.

| Component | Expected up to |
|---|---|
| Chip (CPU and GPU) | 95 °C |
| SSD | 70 °C |
| Battery | 40 °C |

Apple publishes no limits for these components, only an [ambient range of 10 to 35 °C](https://support.apple.com/102336) for Mac laptops. The limits above are this project's estimates, and a heavy workload can push the chip past its limit without any fault.

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/menu-bar-dark.png">
  <img src="docs/assets/menu-bar-light.png" alt="Menu bar panel with CPU, memory, disk, network, battery and temperature readings" width="360">
</picture>
</p>

## Requirements

| | |
|---|---|
| System | macOS 27 or later |
| Processor | Apple silicon |
| To build | Xcode 27 in `/Applications` |
| Languages | English and Brazilian Portuguese |

It does not run on macOS 26 or earlier, on Intel Macs, on Windows or on Linux.

## Install

### Download

1. Download the `.dmg` from [Releases](https://github.com/dev-danilo/mac-clean/releases/latest).
2. Open it and drag MacClean to Applications.
3. Open MacClean. macOS says **"MacClean" Not Opened**, because the app is not notarized by Apple. Click **Done**, not Move to Trash.
4. Open System Settings > Privacy & Security, scroll to Security and click **Open Anyway**. Confirm with your password. This is needed only once per downloaded version.

If you trust the build, this Terminal command does the same by removing the quarantine flag, which skips the Gatekeeper check for this app:

```sh
xattr -dr com.apple.quarantine /Applications/MacClean.app
```

### Build from source

```sh
git clone https://github.com/dev-danilo/mac-clean.git
cd mac-clean
scripts/setup-signing.sh
scripts/install.sh
```

`install.sh` builds the app, **replaces** `/Applications/MacClean.app` if it is already there, and opens it. On first launch a short tour explains the permissions.

<details>
<summary>Signing, updating, uninstalling and common problems</summary>

- **Signing:** `setup-signing.sh` creates a local certificate named "MacClean Local Signing" in your login keychain, so macOS keeps the permissions between builds. If macOS asks whether `codesign` may use the key, choose Always Allow. To sign with your own Apple Development team, copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and set your team ID.
- **Update:** `git pull && scripts/install.sh`.
- **Uninstall:** turn off "open at login" in Settings, quit the app, then delete `/Applications/MacClean.app` and `~/Library/Application Support/local.macclean`, and run `defaults delete local.macclean`. The certificate can be removed in Keychain Access.
- **A scan finds little:** grant Full Disk Access.
- **Permissions lost after a rebuild:** run `setup-signing.sh` and install again.
- **Build fails:** check that Xcode 27 is installed and opened once. Set `DEVELOPER_DIR` if it lives elsewhere.

</details>

## Permissions

| Permission | Used for | Without it |
|---|---|---|
| Full Disk Access | reading protected parts of `Library` | the app works but finds less |
| Automation (Finder) | removing App Store and installer apps | those apps cannot be uninstalled |
| Automation (System Events) | reading and changing login items | login items cannot be managed |
| Notifications | scheduled scan and alerts | no notifications |
| Login item | opening with the Mac | you open it yourself |
| Administrator password | `/Library` items and some tune-up tasks | those actions do not run |

## Safety and privacy

- Scanning only reads.
- The Trash is the default. The exceptions, shown before you confirm, are: emptying the Trash, cleaning external disks, removing git worktrees and unavailable simulators, deleting local Time Machine snapshots, and erasing Firefox history.
- Permanent deletion requires holding the button.
- A fixed guard refuses Keychains, Mail, Messages, the Photos library, iCloud Drive, other users' folders and system folders.
- No account and no telemetry. Only the App Updater uses the network.

## Terms of use

The software is provided as is, without warranty, under the [MIT license](LICENSE). Review the selection before cleaning and keep a backup. You are responsible for what you remove. This project is not affiliated with Apple or with any app shown or mentioned; trademarks belong to their owners.

## Known limitations

- Background items are read only and depend on an undocumented macOS format.
- Temperatures come from a private macOS API, so a macOS update can make the rows disappear.
- Notes, Contacts, Calendar and Safari data are not on the guard's fixed list.
- Memory targets are not met yet in the menu bar alone, or after visiting every channel ([measurements](docs/MEDICOES.md), in Portuguese).

## Development

| Path | Content |
|---|---|
| `MacClean/` | SwiftUI app |
| `Packages/MacCleanKit/` | scanners, removal core and tests |
| `scripts/` | build, test, install and measure |
| `docs/` | [specification](docs/FUNCIONALIDADES.md), [plan](docs/PLANO-DE-IMPLEMENTACAO.md) and [QA](docs/QA.md), in Portuguese |

```sh
scripts/build.sh
scripts/test.sh
```

To contribute, open an issue first, keep removal code inside `CleanCore`, add tests that never touch real files, use Conventional Commits and do not add dependencies.

## License

[MIT](LICENSE)
