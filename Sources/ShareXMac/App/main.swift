import AppKit

// Classic AppKit entry point. We deliberately do NOT use the SwiftUI `@main App`
// lifecycle: with a MenuBarExtra-style app, SwiftUI did not reliably auto-open the
// main window or fire the app-delegate launch callback when launched via Finder/`open`.
// A plain NSApplication + AppDelegate is fully reliable for menu-bar + window apps.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
