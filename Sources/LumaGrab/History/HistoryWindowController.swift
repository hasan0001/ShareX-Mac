import AppKit
import SwiftUI

final class HistoryWindowController: NSWindowController {

    static let shared: HistoryWindowController = {
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 500),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered, defer: false)
        win.title = "LumaGrab History"
        win.center()
        let wc = HistoryWindowController(window: win)
        win.contentView = NSHostingView(rootView: HistoryView())
        return wc
    }()

    override func showWindow(_ sender: Any?) {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(sender)
    }
}

struct HistoryView: View {
    @ObservedObject private var manager = HistoryManager.shared
    @State private var search = ""
    @State private var selected: UUID? = nil

    var filtered: [HistoryItem] {
        if search.isEmpty { return manager.items }
        return manager.items.filter {
            ($0.localPath?.localizedCaseInsensitiveContains(search) == true) ||
            ($0.remoteURL?.absoluteString.localizedCaseInsensitiveContains(search) == true)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Search…", text: $search).textFieldStyle(.roundedBorder)
                Spacer()
                Button("Clear All", role: .destructive) { manager.clearAll() }
                    .disabled(manager.items.isEmpty)
            }
            .padding(8)
            Divider()

            if filtered.isEmpty {
                Spacer()
                Text("No captures yet").foregroundStyle(.secondary)
                Spacer()
            } else {
                List(filtered, selection: $selected) { item in
                    HistoryRow(item: item)
                        .tag(item.id)
                }
            }
        }
        .frame(minWidth: 600, minHeight: 400)
    }
}

struct HistoryRow: View {
    let item: HistoryItem
    @ObservedObject private var manager = HistoryManager.shared

    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail
            if let img = item.image {
                Image(nsImage: img)
                    .resizable().scaledToFill()
                    .frame(width: 80, height: 60)
                    .clipped()
                    .cornerRadius(4)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary.opacity(0.3)))
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.15))
                    .frame(width: 80, height: 60)
                    .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.date, style: .date).bold() + Text("  ") +
                Text(item.date, style: .time).foregroundStyle(.secondary)

                if let path = item.localPath {
                    Text(path).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                if let url = item.remoteURL {
                    Text(url.absoluteString).font(.caption).foregroundStyle(.blue).lineLimit(1)
                }
            }
            Spacer()

            VStack(spacing: 6) {
                if let url = item.remoteURL {
                    Button { ClipboardManager.copy(string: url.absoluteString) }
                    label: { Image(systemName: "link") }
                    .buttonStyle(.borderless).help("Copy URL")
                }
                if let path = item.localPath {
                    Button { NSWorkspace.shared.selectFile(path, inFileViewerRootedAtPath: "") }
                    label: { Image(systemName: "folder") }
                    .buttonStyle(.borderless).help("Show in Finder")
                }
                Button(role: .destructive) { manager.remove(item) }
                label: { Image(systemName: "trash").foregroundStyle(.red) }
                .buttonStyle(.borderless).help("Delete")
            }
        }
        .padding(.vertical, 4)
    }
}
