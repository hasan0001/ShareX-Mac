# LumaGrab

LumaGrab is an independent native macOS screenshot, screen recording, annotation, and upload utility built with Swift, SwiftUI, AppKit, ScreenCaptureKit, and Vision.

## Status

The project targets macOS 14 or newer and currently includes:

- Full-screen, active-window, and region screenshots
- Screen recording using ScreenCaptureKit
- Global capture hotkeys
- Screenshot history and clipboard integration
- A native image editor
- OCR, QR code, color picker, and hash-checking tools
- Upload destinations including Imgur, Dropbox, S3-compatible storage, FTP, GitHub Gist, Pastebin, Hastebin, Discord webhooks, Azure Blob Storage, custom HTTP endpoints, local files, and clipboard-only output

LumaGrab is an early prototype. Bug reports and macOS testing are welcome.

## AI transparency and lineage

Development used substantial AI assistance. The maintainer reviewed and tested the resulting source and application.

LumaGrab was built from scratch in Swift. A source and history audit found no copied ShareX or XerahS source code. The previously reused ShareX name, icon, and default Imgur client ID were removed. LumaGrab remains GPLv3 by the maintainer's choice, not because it claims to be an official derivative.

## Requirements

- macOS 14+
- Xcode or a Swift 5.9+ toolchain
- Screen Recording and Accessibility permissions for capture and global hotkeys

## Build

```bash
swift build -c debug
```

Create an ad-hoc-signed application bundle:

```bash
make release
open .build/LumaGrab.app
```

Install locally:

```bash
make install
```

The first launch may request Screen Recording, Accessibility, and notification permissions. Grant only the permissions needed for the features you use.

## Verification

GitHub Actions builds the Swift package on macOS, creates the application bundle, validates its property list and code signature, starts the executable for a smoke test, and uploads the packaged artifact.

## Security note

Uploader credentials are user-supplied settings. Do not commit tokens or credentials. This prototype currently uses macOS user defaults for configuration and should not be treated as a hardened secrets vault. Imgur uploads require the user to provide their own client ID.

## Relationship to ShareX and XerahS

[ShareX](https://github.com/ShareX/ShareX) and [XerahS](https://github.com/ShareX/XerahS) are official ShareX Team products. LumaGrab is independent, is not a fork, and is not endorsed or supported by the ShareX Team. The topics on this repository are references for discoverability, not claims of affiliation.

## License

GNU General Public License v3.0. See `LICENSE.txt`.
