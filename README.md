# ShareX for macOS - Community Prototype

An unofficial native macOS implementation of core [ShareX](https://github.com/ShareX/ShareX) workflows, built with Swift, SwiftUI, AppKit, ScreenCaptureKit, and Vision. It is being offered to the ShareX Team for evaluation as a possible macOS port.

> [!IMPORTANT]
> This is currently a community prototype, not an official ShareX release. Official status, adoption, naming, and support remain decisions for the ShareX Team.

## Status

The project builds as a native macOS application targeting macOS 14 or newer. It currently includes:

- Full-screen, active-window, specific-window, region, and repeat-region screenshots
- Screen recording using ScreenCaptureKit, with live window switching mid-recording (no need to stop and restart)
- Global capture hotkeys
- Screenshot history with thumbnails, and clipboard integration
- A native image editor
- OCR, QR code generation and scanning, color picker, and hash-checking tools
- Launch at login
- Automatic light/dark UI theme that follows macOS's own day/night appearance switch
- Upload destinations including Imgur, Dropbox, S3-compatible storage, FTP, GitHub Gist, Pastebin, Hastebin, Discord webhooks, Azure Blob Storage, custom HTTP endpoints, local files, and clipboard-only output

This is a prototype rather than a feature-complete replacement for the Windows application. Bug reports and macOS testing are welcome.

## AI transparency

Development used substantial AI assistance. The project owner reviewed and tested the resulting source and macOS application. Known limitations are documented in this repository.

## Requirements

- macOS 14+
- Xcode/Swift toolchain with Swift 5.9+
- Screen Recording and Accessibility permissions for capture and global hotkeys

## Build

```bash
swift build -c debug
```

Create an ad-hoc-signed application bundle:

```bash
make release
open .build/ShareX.app
```

Install locally:

```bash
make install
```

The first launch may request Screen Recording, Accessibility, and notification permissions. Grant only the permissions needed for the features you use.

## Verification

There's no CI pipeline set up yet, so treat a clean local build as the current verification step:

```bash
swift build -c release
make bundle
codesign --verify --deep --strict .build/ShareX.app
plutil -lint .build/ShareX.app/Contents/Info.plist
```

A GitHub Actions workflow that runs these checks on every push is on the list, not live yet.

## Security note

Uploader credentials are user-supplied settings. Do not commit tokens or credentials. This prototype currently uses macOS user defaults for configuration and should not be treated as a hardened secrets vault. Imgur uploads require users to provide their own client ID.

## Relationship to ShareX and XerahS

[ShareX](https://github.com/ShareX/ShareX) and [XerahS](https://github.com/ShareX/XerahS) are official ShareX Team products. This community prototype was created to propose a native macOS implementation for possible ShareX Team evaluation and adoption. It is not official unless and until the ShareX Team accepts it. The repository uses the `sharex` and `xerahs` topics so GitHub can associate relevant projects, as suggested by the ShareX Team.

## License

GNU General Public License v3.0. See `LICENSE.txt`.
