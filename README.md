# Macy

Macy is a desktop pet for macOS. Click your pet to check free space and see which developer caches you can review. Macy works locally with SwiftUI and AppKit, with no account, network access or background service.

![Choose a kitten, corgi, rabbit or penguin](docs/macy-pets.png)

[Try the pets and sample scan](https://krizn.me/Macy/) · **[Download Macy for Apple silicon](https://github.com/bip-krishna/Macy/releases/download/v1.0.0/Macy-1.0.0-arm64.dmg)** · [All releases and checksums](https://github.com/bip-krishna/Macy/releases) · [Build from source](#build-and-check)

## Install

The v1.0.0 DMG requires an Apple silicon Mac with macOS 14 or later. The app has an ad hoc signature and has not been notarized by Apple. macOS may block the downloaded build. See [Apple’s app safety guide](https://support.apple.com/en-us/102445) or build from the source below.

If you have the previous version, quit it before opening Macy. Your preferences and desktop position carry over.

1. Download and open the disk image.
2. Drag **Macy** onto **Applications**, then eject the disk image.
3. Open **Macy** from Applications. Click your pet or the paw in the menu bar to see storage.

To verify the download, save both the DMG and its companion checksum in the same folder. Run this command there.

```sh
shasum -a 256 -c Macy-1.0.0-arm64.dmg.sha256
```

## Using Macy

Click **Pets** on the dashboard, or right-click the pet and open **Choose pet** to pick a kitten, corgi, rabbit or penguin. You can also switch in Preferences. Macy remembers your choice.

Drag your pet to move it. Right-click your pet or menu bar paw for shortcuts, including **Quit Macy**. Closing the dashboard keeps the pet running.

The app scans at launch, checks free space about every 30 minutes and can repeat the scan daily while running. A daily scan waits while you are on a detail or settings page. Use **Scan again** to refresh manually. The gear changes the low-space threshold (20 GB initially), daily scans, visibility and animation. Your pet also respects Reduce Motion. Launch at login is off.

## What gets reviewed

| Area | What Macy does |
| --- | --- |
| Quick cleanup | Offers one batch of npm blobs with no reference in any validated index record, unchanged for at least 30 days. Open the row to view the file list. The batch always requires confirmation. |
| Review first | Lets you individually select old Homebrew bottle archives. Also estimates Chrome cached images and code, and pip HTTP downloads. It provides guidance only for Chrome and pip. |
| Protected | Shows sizes for simulator devices, device symbols, build data, other npm content, uv, developer runtimes, app updates and Playwright. A separate button measures Docker’s default disk image only if you choose it. No cleanup action is available for these categories. |

**Keep npm downloads if you rely on offline installs.** The digest in a lockfile can still point to a file that is absent from the cache index. Removing downloads can require internet access, and a remote package may no longer be available. Finish all package installations before approving any move. Recent cache activity can block a move for five minutes. A partial Homebrew download also blocks cleanup. These guards cannot identify every reader.

Macy checks the standard locations beneath your home folder. Custom cache paths are outside this version. macOS manages [System Data](https://support.apple.com/en-ie/102624) across many locations. The dashboard measures free disk capacity and allocated file sizes in the listed folders. Shared APFS blocks, purgeable data and snapshots can make the actual change in free space different from the estimate. Some categories may be inaccessible. A partial reading is marked with ≥ or Unavailable.

## File safety

- No changes happen during a scan. Only npm’s SHA-512 content store and the Homebrew bottle downloads folder have cleanup actions. Installed packages, projects, Chrome site data, Docker volumes and system files are outside the cleanup rules.
- The npm scanner reads cache index metadata locally and checks record hashes. It retains even superseded references. If the layout is unfamiliar or the index is incomplete, cleanup is disabled. Cached package contents are never executed.
- Before a move, Macy repeats the scan and checks file identity, ownership, type, links, timestamps and size. It groups approved files on the same volume and asks macOS to move the group to Trash. It tries to roll back failed transfers without overwriting new files.
- **Moving files to Trash does not free the space yet.** Inspect the named Macy folder in Trash. To reclaim space, permanently delete only that folder in Finder once you are sure. Macy never empties Trash.
- Finder’s **Put Back** restores the group to `~/Library/Caches`. The next scan flags unfinished or returned groups. Inside an npm group, the path starting with `content-v2/sha512` is relative to `~/.npm/_cacache`. Homebrew archives belong under `~/Library/Caches/Homebrew/downloads`. If you restore individual files, keep existing files in place and avoid replacing anything downloaded since the move.
- No admin helper or Full Disk Access is required. A user-initiated Docker measurement may trigger a macOS prompt for another app’s data. You can skip it. The app stores preferences and the pet position in local defaults. It keeps scan results in memory.

## Build and check

Install Xcode with Swift 6.2 or later. The package has no third-party dependencies. From the repository root, run the tests, build the app and check the scanner.

```sh
scripts/swift.sh test
scripts/package.sh
dist/Macy.app/Contents/MacOS/Macy --scan-only
```

Open `dist/Macy.app` in Finder to use the desktop pet. The last command above prints a read-only summary without filenames. Tests use generated temporary homes and a fake Trash. The debug executable also supports `--render-previews` to render its own dashboard into `.build/previews` using current measurements.

Run `scripts/dmg.sh` to build a disk image for the current Mac’s architecture. It creates a fresh app, checks the signature inside the mounted image and writes the DMG and SHA-256 file to `dist/`. Quit the current copy before replacing it.

To uninstall, quit Macy and remove the app bundle. There is no login item or daemon to remove.

## Website

[The Macy website](https://krizn.me/Macy/) is published by GitHub Pages from `main` in `docs/`. Its storage demo uses fictional data. Serve that folder locally with `python3 -m http.server 8765 --bind 127.0.0.1 --directory docs`. No web build or package installation is required.

Run `scripts/gallery.sh` on macOS after changing the pets to regenerate the lineup and four animation sheets from the app’s Swift artwork. When publishing a new DMG, update the download links, version and checksum link in `docs/index.html` and this README after the release assets are available.

Fonts and icons are served locally. The licenses for [DM Sans](docs/assets/LICENSE-dm-sans.txt), [Fredoka](docs/assets/LICENSE-fredoka.txt), [Caveat](docs/assets/LICENSE-caveat.txt) and [Tabler Icons](docs/assets/LICENSE-icons.txt) are included with the site.
