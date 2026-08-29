import SwiftUI
import AppKit
import ServiceManagement

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem { Label("General",       systemImage: "gearshape") }
            HotkeySettingsTab()
                .tabItem { Label("Hotkeys",       systemImage: "keyboard") }
            AfterCaptureSettingsTab()
                .tabItem { Label("After Capture", systemImage: "arrow.right.circle") }
            UploaderSettingsTab()
                .tabItem { Label("Uploaders",     systemImage: "arrow.up.circle") }
        }
        .padding(20)
        .frame(minWidth: 600, minHeight: 480)
    }
}

// MARK: - General

struct GeneralSettingsTab: View {
    @ObservedObject private var s = AppSettings.shared

    var body: some View {
        Form {
            Section("Screen Capture") {
                Toggle("Include cursor in screenshots", isOn: $s.captureCursor)
                Toggle("Delay before capture", isOn: $s.captureWithDelay)
                if s.captureWithDelay {
                    Stepper("Delay: \(Int(s.captureDelaySeconds))s",
                            value: $s.captureDelaySeconds, in: 1...10)
                }
            }
            Section("Screen Recording") {
                Toggle("Show cursor in recordings", isOn: $s.recordingShowCursor)
                Toggle("Open video after stopping", isOn: $s.recordingOpenAfterStop)
            }
            Section("File Saving") {
                HStack {
                    Text("Save to:")
                    Text(s.saveDirectory)
                        .lineLimit(1).truncationMode(.head)
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    Button("Browse…") {
                        let p = NSOpenPanel()
                        p.canChooseDirectories = true; p.canCreateDirectories = true
                        p.canChooseFiles = false
                        if p.runModal() == .OK, let url = p.url {
                            s.saveDirectory = url.path
                        }
                    }
                }
                Picker("Format:", selection: $s.imageFormat) {
                    Text("PNG").tag("PNG")
                    Text("JPEG").tag("JPEG")
                    Text("TIFF").tag("TIFF")
                }
                .pickerStyle(.segmented).frame(maxWidth: 220)
            }
            Section("Startup") {
                Toggle("Launch at Login", isOn: Binding(
                    get: { s.launchAtLogin },
                    set: { val in
                        s.launchAtLogin = val
                        if #available(macOS 13.0, *) {
                            if val {
                                try? SMAppService.mainApp.register()
                            } else {
                                try? SMAppService.mainApp.unregister()
                            }
                        }
                    }
                ))
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Hotkeys

struct HotkeySettingsTab: View {
    @ObservedObject private var s = AppSettings.shared

    var body: some View {
        Form {
            Section("Global Hotkeys") {
                hotkeyRow("Capture Full Screen", binding: Binding(
                    get: { s.hotkeyFullScreen },   set: { s.hotkeyFullScreen = $0 }))
                hotkeyRow("Capture Active Window", binding: Binding(
                    get: { s.hotkeyActiveWindow }, set: { s.hotkeyActiveWindow = $0 }))
                hotkeyRow("Capture Region", binding: Binding(
                    get: { s.hotkeyRegion },       set: { s.hotkeyRegion = $0 }))
            }
            Section {
                Text("Click a button and press any key combination to record a hotkey. Right-click to clear.")
                    .foregroundStyle(.secondary).font(.caption)
            }
        }
        .formStyle(.grouped)
    }

    private func hotkeyRow(_ label: String, binding: Binding<HotkeyConfig>) -> some View {
        HStack {
            Text(label)
            Spacer()
            HotkeyRecorder(config: binding)
        }
    }
}

struct HotkeyRecorder: View {
    @Binding var config: HotkeyConfig
    @State private var isRecording = false

    var body: some View {
        Button(isRecording ? "Press a key…" : config.displayString) {
            isRecording.toggle()
        }
        .buttonStyle(.bordered)
        .background {
            if isRecording {
                HotkeyListenerRepresentable(onKey: { kc, mod in
                    config = HotkeyConfig(keyCode: kc, modifiers: mod)
                    isRecording = false
                })
                .frame(width: 0, height: 0)
            }
        }
        .contextMenu {
            Button("Clear", role: .destructive) {
                config = HotkeyConfig(keyCode: 0, modifiers: 0)
            }
        }
    }
}

struct HotkeyListenerRepresentable: NSViewRepresentable {
    let onKey: (Int, Int) -> Void
    func makeNSView(context: Context) -> HotkeyListenerView {
        let v = HotkeyListenerView(); v.onKey = onKey
        DispatchQueue.main.async { v.window?.makeFirstResponder(v) }
        return v
    }
    func updateNSView(_ v: HotkeyListenerView, context: Context) {}
}
final class HotkeyListenerView: NSView {
    var onKey: ((Int, Int) -> Void)?
    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with e: NSEvent) {
        guard e.keyCode != 53 else { return }
        onKey?(Int(e.keyCode), Int(e.modifierFlags.rawValue))
    }
}

// MARK: - After capture

struct AfterCaptureSettingsTab: View {
    @ObservedObject private var s = AppSettings.shared

    var body: some View {
        Form {
            Section("After Capture") {
                Toggle("Open in image editor",        isOn: $s.openEditorAfterCapture)
                Toggle("Copy image to clipboard",     isOn: $s.copyToClipboardAfterCapture)
                Toggle("Save to file",                isOn: $s.saveToFileAfterCapture)
                Toggle("Show in Finder",              isOn: $s.showInFinderAfterCapture)
                    .disabled(!s.saveToFileAfterCapture)
                Toggle("Copy file path to clipboard", isOn: $s.copyFilePathAfterCapture)
                    .disabled(!s.saveToFileAfterCapture)
                Toggle("Upload automatically",        isOn: $s.uploadAfterCapture)
            }
            Section("After Upload") {
                Toggle("Copy link to clipboard", isOn: $s.copyLinkAfterUpload)
                    .disabled(!s.uploadAfterCapture)
                Toggle("Shorten URL (TinyURL)",  isOn: $s.shortenURLAfterUpload)
                    .disabled(!s.uploadAfterCapture)
                Toggle("Open in browser",        isOn: $s.openBrowserAfterUpload)
                    .disabled(!s.uploadAfterCapture)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Uploaders

struct UploaderSettingsTab: View {
    @ObservedObject private var s = AppSettings.shared
    private let manager = UploaderManager.shared

    var body: some View {
        HSplitView {
            List(manager.uploaderNames, id: \.self, selection: Binding(
                get: { s.activeUploaderName },
                set: { s.activeUploaderName = $0 ?? s.activeUploaderName }
            )) { name in
                Label(name, systemImage: icon(for: name))
            }
            .listStyle(.sidebar)
            .frame(minWidth: 150, maxWidth: 170)

            ScrollView {
                Group {
                    switch s.activeUploaderName {
                    case "Imgur":            ImgurForm()
                    case "Dropbox":          DropboxForm()
                    case "Amazon S3":        S3Form()
                    case "FTP":              FTPForm()
                    case "Custom":           CustomForm()
                    case "GitHub Gist":      GitHubGistForm()
                    case "Pastebin":         PastebinForm()
                    case "Hastebin":         HasteForm()
                    case "Discord Webhook":  DiscordForm()
                    case "Azure Storage":    AzureForm()
                    case "Clipboard only":
                        Text("No configuration needed.\nImages are copied to the clipboard directly.")
                            .foregroundStyle(.secondary).padding()
                    case "Save to file":
                        Text("Images are saved to your configured directory.\nSee the General tab to change it.")
                            .foregroundStyle(.secondary).padding()
                    default:
                        Text("Select an uploader from the list.").foregroundStyle(.secondary).padding()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding()
        }
        .frame(minHeight: 320)
    }

    private func icon(for name: String) -> String {
        switch name {
        case "Imgur":           return "photo.on.rectangle"
        case "Dropbox":         return "doc.fill"
        case "Amazon S3":       return "cloud"
        case "FTP":             return "server.rack"
        case "Custom":          return "link"
        case "GitHub Gist":     return "chevron.left.forwardslash.chevron.right"
        case "Pastebin":        return "doc.plaintext"
        case "Hastebin":        return "doc.text"
        case "Discord Webhook": return "bubble.left.and.bubble.right"
        case "Azure Storage":   return "externaldrive.connected.to.line.below"
        case "Clipboard only":  return "doc.on.clipboard"
        case "Save to file":    return "folder"
        default:                return "questionmark"
        }
    }
}

// MARK: - Per-uploader forms

struct ImgurForm: View {
    @ObservedObject private var s = AppSettings.shared
    var body: some View {
        Form {
            Section("Imgur") {
                TextField("Client ID", text: $s.imgurClientID)
                Text("Using the default anonymous client ID. For higher rate limits, register your own at api.imgur.com.")
                    .foregroundStyle(.secondary).font(.caption)
            }
        }.formStyle(.grouped)
    }
}

struct DropboxForm: View {
    @ObservedObject private var s = AppSettings.shared
    var body: some View {
        Form {
            Section("Dropbox") {
                SecureField("Access Token", text: $s.dropboxAccessToken)
                TextField("Upload path", text: $s.dropboxUploadPath)
                Text("Create a Personal Access Token in your Dropbox App Console.")
                    .foregroundStyle(.secondary).font(.caption)
            }
        }.formStyle(.grouped)
    }
}

struct S3Form: View {
    @ObservedObject private var s = AppSettings.shared
    var body: some View {
        Form {
            Section("Amazon S3 / S3-Compatible (R2, B2, MinIO)") {
                TextField("Bucket name",   text: $s.s3Bucket)
                TextField("Region",        text: $s.s3Region)
                TextField("Access Key ID", text: $s.s3AccessKey)
                SecureField("Secret Access Key", text: $s.s3SecretKey)
                TextField("Custom endpoint (optional, for R2/B2/MinIO)", text: $s.s3Endpoint)
                TextField("Custom domain (optional, e.g. cdn.example.com)", text: $s.s3CustomDomain)
                TextField("Path prefix (optional)",     text: $s.s3Prefix)
                Picker("ACL:", selection: $s.s3ACL) {
                    Text("None (recommended)").tag("")
                    Text("public-read").tag("public-read")
                    Text("private").tag("private")
                    Text("public-read-write").tag("public-read-write")
                }.pickerStyle(.menu).frame(maxWidth: 240)
                Text("Leave ACL as None for modern buckets. Use public-read only if your bucket has ACLs enabled and Block Public Access off.")
                    .foregroundStyle(.secondary).font(.caption)
            }
        }.formStyle(.grouped)
    }
}

struct FTPForm: View {
    @ObservedObject private var s = AppSettings.shared
    var body: some View {
        Form {
            Section("FTP Server") {
                TextField("Host", text: $s.ftpHost)
                Stepper("Port: \(s.ftpPort)", value: $s.ftpPort, in: 1...65535)
                TextField("Username", text: $s.ftpUsername)
                SecureField("Password", text: $s.ftpPassword)
                TextField("Remote path", text: $s.ftpRemotePath)
                TextField("Public base URL", text: $s.ftpBaseURL)
            }
        }.formStyle(.grouped)
    }
}

struct GitHubGistForm: View {
    @ObservedObject private var s = AppSettings.shared
    var body: some View {
        Form {
            Section("GitHub Gist") {
                SecureField("Personal Access Token", text: $s.githubToken)
                Toggle("Public gists", isOn: $s.gistPublic)
                Text("Create a token at github.com/settings/tokens with the 'gist' scope.")
                    .foregroundStyle(.secondary).font(.caption)
            }
        }.formStyle(.grouped)
    }
}

struct PastebinForm: View {
    @ObservedObject private var s = AppSettings.shared
    var body: some View {
        Form {
            Section("Pastebin") {
                SecureField("API Developer Key", text: $s.pastebinAPIKey)
                Text("Get your key at pastebin.com/api.")
                    .foregroundStyle(.secondary).font(.caption)
            }
        }.formStyle(.grouped)
    }
}

struct HasteForm: View {
    @ObservedObject private var s = AppSettings.shared
    var body: some View {
        Form {
            Section("Hastebin") {
                TextField("Server URL (blank = hastebin.com)", text: $s.hasteServerURL)
                Text("Works with any self-hosted Hastebin instance.")
                    .foregroundStyle(.secondary).font(.caption)
            }
        }.formStyle(.grouped)
    }
}

struct DiscordForm: View {
    @ObservedObject private var s = AppSettings.shared
    var body: some View {
        Form {
            Section("Discord Webhook") {
                TextField("Webhook URL", text: $s.discordWebhookURL)
                Text("Create a webhook in your Discord server: Channel Settings → Integrations → Webhooks.")
                    .foregroundStyle(.secondary).font(.caption)
            }
        }.formStyle(.grouped)
    }
}

struct AzureForm: View {
    @ObservedObject private var s = AppSettings.shared
    var body: some View {
        Form {
            Section("Azure Blob Storage") {
                TextField("Account name",   text: $s.azureAccountName)
                SecureField("Account key",  text: $s.azureAccountKey)
                TextField("Container name", text: $s.azureContainerName)
                TextField("Custom domain (optional)", text: $s.azureCustomDomain)
            }
        }.formStyle(.grouped)
    }
}

struct CustomForm: View {
    @ObservedObject private var s = AppSettings.shared
    @State private var newHeaderKey   = ""
    @State private var newHeaderValue = ""

    var body: some View {
        Form {
            Section("Custom HTTP Uploader") {
                TextField("Upload URL (POST endpoint)", text: $s.customUploadURL)
                TextField("File form field name", text: $s.customFileFormName)
                TextField("Response JSON path for URL (e.g. data.link)", text: $s.customResponseURLPath)
            }
            Section("Extra Headers") {
                ForEach(Array(s.customHeaders.keys.sorted()), id: \.self) { key in
                    HStack {
                        Text(key).bold()
                        Text(s.customHeaders[key] ?? "").foregroundStyle(.secondary).lineLimit(1)
                        Spacer()
                        Button(role: .destructive) {
                            var h = s.customHeaders; h.removeValue(forKey: key); s.customHeaders = h
                        } label: { Image(systemName: "trash") }
                        .buttonStyle(.plain)
                    }
                }
                HStack {
                    TextField("Header name", text: $newHeaderKey)
                    TextField("Value",       text: $newHeaderValue)
                    Button("Add") {
                        guard !newHeaderKey.isEmpty else { return }
                        var h = s.customHeaders; h[newHeaderKey] = newHeaderValue; s.customHeaders = h
                        newHeaderKey = ""; newHeaderValue = ""
                    }.disabled(newHeaderKey.isEmpty)
                }
            }
        }.formStyle(.grouped)
    }
}
