import SwiftUI
import AppKit

/// The main LumaGrab application window - a sidebar + detail layout that mirrors the
/// Windows LumaGrab MainForm (capture methods, task/history list, tools, destinations, settings).
struct MainWindowView: View {
    @EnvironmentObject private var coordinator: CaptureCoordinator
    @State private var section: MainSection = .capture

    var body: some View {
        NavigationSplitView {
            List(MainSection.allCases, selection: $section) { sec in
                Label(sec.title, systemImage: sec.icon).tag(sec)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 240)
            .listStyle(.sidebar)
        } detail: {
            Group {
                switch section {
                case .capture:    CapturePanel()
                case .history:    HistoryView()
                case .tools:      ToolsPanel()
                case .uploaders:  UploaderSettingsTab()
                case .settings:   MainSettingsPanel()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(section.title)
        }
        .frame(minWidth: 820, minHeight: 560)
    }
}

enum MainSection: String, CaseIterable, Identifiable {
    case capture, history, tools, uploaders, settings
    var id: String { rawValue }
    var title: String {
        switch self {
        case .capture:   return "Capture"
        case .history:   return "History"
        case .tools:     return "Tools"
        case .uploaders: return "Destinations"
        case .settings:  return "Settings"
        }
    }
    var icon: String {
        switch self {
        case .capture:   return "camera.viewfinder"
        case .history:   return "clock.arrow.circlepath"
        case .tools:     return "wrench.and.screwdriver"
        case .uploaders: return "arrow.up.circle"
        case .settings:  return "gearshape"
        }
    }
}

// MARK: - Capture panel

struct CapturePanel: View {
    @EnvironmentObject private var coordinator: CaptureCoordinator
    @ObservedObject private var s = AppSettings.shared

    private let columns = [GridItem(.adaptive(minimum: 170), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Capture").font(.title2).bold()

                LazyVGrid(columns: columns, spacing: 14) {
                    CaptureTile(title: "Full Screen", subtitle: "⌃⌥3", icon: "display") {
                        coordinator.capture(.fullScreen)
                    }
                    CaptureTile(title: "Active Window", subtitle: "⌃⌥4", icon: "macwindow") {
                        coordinator.capture(.activeWindow)
                    }
                    CaptureTile(title: "Region", subtitle: "⌃⌥5", icon: "selection.pin.in.out") {
                        coordinator.capture(.region)
                    }
                    CaptureTile(title: "Specific Window", subtitle: "Hover & click a window", icon: "rectangle.on.rectangle") {
                        coordinator.capture(.windowPicker)
                    }
                    CaptureTile(title: "Repeat Last Region", subtitle: "Same area", icon: "arrow.clockwise",
                                disabled: !coordinator.hasLastRegion) {
                        coordinator.capture(.lastRegion)
                    }
                    CaptureTile(title: coordinator.isRecording ? "Stop Recording" : "Screen Recording",
                                subtitle: coordinator.isRecording ? "Recording…" : "Choose window or full screen",
                                icon: coordinator.isRecording ? "stop.circle.fill" : "record.circle",
                                tint: coordinator.isRecording ? .red : .accentColor) {
                        coordinator.isRecording ? coordinator.stopRecording() : coordinator.startRecording()
                    }
                }

                Divider()

                Text("After Capture").font(.headline)
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Open in image editor",       isOn: $s.openEditorAfterCapture)
                    Toggle("Copy image to clipboard",    isOn: $s.copyToClipboardAfterCapture)
                    Toggle("Save image to file",         isOn: $s.saveToFileAfterCapture)
                    Toggle("Upload to destination",      isOn: $s.uploadAfterCapture)
                }

                HStack(spacing: 6) {
                    Text("Active destination:").foregroundStyle(.secondary)
                    Picker("", selection: $s.activeUploaderName) {
                        ForEach(UploaderManager.shared.uploaderNames, id: \.self) { Text($0).tag($0) }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 220)
                }

                HStack {
                    Text("Saving to:").foregroundStyle(.secondary)
                    Text(s.saveDirectory).lineLimit(1).truncationMode(.middle)
                    Button("Open Folder") {
                        let dir = URL(fileURLWithPath: s.saveDirectory)
                        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(dir)
                    }
                }
                .font(.callout)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct CaptureTile: View {
    let title: String
    let subtitle: String
    let icon: String
    var tint: Color = .accentColor
    var disabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 28)).foregroundStyle(tint)
                Text(title).font(.headline).multilineTextAlignment(.center)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 120)
            .padding(.vertical, 8)
            .background(Color(.controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.2)))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }
}

// MARK: - Tools panel

struct ToolsPanel: View {
    private let columns = [GridItem(.adaptive(minimum: 170), spacing: 14)]
    @EnvironmentObject private var coordinator: CaptureCoordinator

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Tools").font(.title2).bold()
                LazyVGrid(columns: columns, spacing: 14) {
                    CaptureTile(title: "Color Picker", subtitle: "Sample a pixel", icon: "eyedropper") {
                        ColorPickerWindowController.shared.showWindow(nil)
                    }
                    CaptureTile(title: "OCR", subtitle: "Read text from screen", icon: "text.viewfinder") {
                        coordinator.captureForOCR()
                    }
                    CaptureTile(title: "QR Code", subtitle: "Generate / scan", icon: "qrcode") {
                        QRCodeWindowController.shared.showWindow(nil)
                    }
                    CaptureTile(title: "Hash Checker", subtitle: "MD5 / SHA", icon: "number") {
                        HashCheckerWindowController.shared.showWindow(nil)
                    }
                    CaptureTile(title: "Upload from Clipboard", subtitle: "Image on clipboard", icon: "doc.on.clipboard") {
                        coordinator.uploadFromClipboard()
                    }
                    CaptureTile(title: "Upload File", subtitle: "Choose an image", icon: "arrow.up.doc") {
                        coordinator.uploadFile()
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Settings panel (embeds the existing tabbed settings)

struct MainSettingsPanel: View {
    var body: some View {
        SettingsView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
