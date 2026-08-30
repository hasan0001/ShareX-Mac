# ShareX for macOS — Community Prototype

An unofficial, native macOS reimplementation of core [ShareX](https://github.com/ShareX/ShareX) workflows using Swift, SwiftUI, AppKit, ScreenCaptureKit, and Vision.

> [!IMPORTANT]
> This is an independent community prototype. It is not an official ShareX release and is not endorsed or supported by the ShareX maintainers.

## Status

The project builds as a native macOS application targeting macOS 14 or newer. It currently includes:

- Full-screen, active-window, and region screenshots
- Screen recording using ScreenCaptureKit
- Global capture hotkeys
- Screenshot history and clipboard integration
- A native image editor
- OCR, QR code, color picker, and hash-checking tools
- Upload destinations including Imgur, Dropbox, S3-compatible storage, FTP, GitHub Gist, Pastebin, Hastebin, Discord webhooks, Azure Blob Storage, custom HTTP endpoints, local files, and clipboard-only output

This is a prototype rather than a feature-complete replacement for the Windows application. Bug reports and macOS testing are welcome.

## AI transparency

This port was vibe-coded with AI assistance. AI helped accelerate implementation and iteration; the resulting source and macOS application were reviewed and tested by the project owner. The repository intentionally does not include editor-specific AI configuration, prompts, transcripts, or attribution artifacts.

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

GitHub Actions builds the Swift package on macOS, creates the `.app` bundle, validates its property list, and verifies its ad-hoc code signature. See the latest workflow run for current build status.

## Security note

Uploader credentials are user-supplied settings. Do not commit tokens or credentials. This prototype currently uses macOS user defaults for configuration and should not be treated as a hardened secrets vault.

## Relationship to ShareX

ShareX is a Windows application maintained at [ShareX/ShareX](https://github.com/ShareX/ShareX). This project is a native Swift experiment intended to demonstrate that a useful subset of the ShareX workflow can run on macOS. The name and icons are used only to describe and demonstrate compatibility goals; ownership remains with their respective rights holders.

## License

GNU General Public License v3.0. See `LICENSE.txt`.
