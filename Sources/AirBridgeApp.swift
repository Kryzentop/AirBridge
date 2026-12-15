import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

@main
@MainActor
final class AirBridgeAppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var store: TransferStore?
    private var stateCancellable: AnyCancellable?
    private var eventMonitor: Any?

    static func main() {
        let app = NSApplication.shared
        let delegate = AirBridgeAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let transferStore = TransferStore()
        self.store = transferStore

        let contentView = AirBridgePopoverView(
            store: transferStore,
            onQuit: { NSApp.terminate(nil) }
        )

        let pop = NSPopover()
        pop.contentSize = NSSize(width: 372, height: 560)
        pop.behavior = .transient
        pop.animates = true
        pop.contentViewController = NSHostingController(rootView: contentView)
        self.popover = pop

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = "AirBridge — Local Network File Sharing"
        }
        self.statusItem = item

        updateStatusIcon(isRunning: false)

        stateCancellable = transferStore.$isServerRunning
            .receive(on: DispatchQueue.main)
            .sink { [weak self] running in
                self?.updateStatusIcon(isRunning: running)
            }

        // Start local HTTP server immediately so AirBridge is ready to scan on launch.
        transferStore.startServer()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        store?.stopServer()
    }

    @objc private func togglePopover(_ sender: Any?) {
        guard let popover, let button = statusItem?.button else { return }

        if popover.isShown {
            closePopover()
        } else {
            store?.refreshNetworkAddress()
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            installOutsideClickMonitor()
        }
    }

    private func closePopover() {
        popover?.performClose(nil)
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    private func installOutsideClickMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
        }
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                if self?.popover?.isShown == true {
                    self?.closePopover()
                }
            }
        }
    }

    private func updateStatusIcon(isRunning: Bool) {
        guard let button = statusItem?.button else { return }
        let symbolName = isRunning ? "antenna.radiowaves.left.and.right" : "antenna.radiowaves.left.and.right.slash"
        let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "AirBridge")?
            .withSymbolConfiguration(config) {
            image.isTemplate = true
            button.image = image
        } else {
            button.title = isRunning ? "AB" : "AB×"
        }
        button.alphaValue = isRunning ? 1.0 : 0.65
    }
}

// MARK: - SwiftUI Popover UI

private enum TransferTab: String, CaseIterable, Identifiable {
    case shared = "Shared"
    case received = "Received"

    var id: String { rawValue }
}

private struct AirBridgePopoverView: View {
    @ObservedObject var store: TransferStore
    let onQuit: () -> Void

    @State private var selectedTab: TransferTab = .shared
    @State private var isDropTargeted: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            Divider()

            ScrollView {
                VStack(spacing: 12) {
                    if let error = store.errorMessage {
                        errorBanner(error)
                    }

                    connectionCard
                    dropzoneCard
                    filesSection
                }
                .padding(14)
            }

            Divider()
            footerSection
        }
        .frame(width: 372, height: 560)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.accentColor, Color.blue.opacity(0.85)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 32, height: 32)

                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("AirBridge")
                    .font(.system(size: 14, weight: .semibold))

                HStack(spacing: 5) {
                    Circle()
                        .fill(store.isServerRunning ? Color.green : (store.isStarting ? Color.orange : Color.secondary))
                        .frame(width: 7, height: 7)

                    Text(statusLabel)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button(action: { store.toggleServer() }) {
                HStack(spacing: 5) {
                    Image(systemName: store.isServerRunning ? "stop.fill" : "play.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text(store.isServerRunning ? "Stop" : "Start")
                        .font(.system(size: 12, weight: .semibold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(store.isServerRunning ? Color.red.opacity(0.14) : Color.accentColor.opacity(0.16))
                )
                .foregroundStyle(store.isServerRunning ? Color.red : Color.accentColor)
            }
            .buttonStyle(.plain)
            .disabled(store.isStarting)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var statusLabel: String {
        if store.isStarting { return "Starting on port \(store.port)…" }
        if store.isServerRunning { return "Sharing on port \(store.port)" }
        return "Server stopped"
    }

    // MARK: - Error Banner

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .font(.system(size: 12))
                .padding(.top, 1)

            Text(message)
                .font(.system(size: 11.5))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            Button {
                store.errorMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.orange.opacity(0.12))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.orange.opacity(0.3), lineWidth: 1)
                )
        )
    }

    // MARK: - Connection & QR Card

    private var connectionCard: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                qrPreview

                VStack(alignment: .leading, spacing: 8) {
                    Text("Scan or open URL")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)

                    if let url = store.serverURLString {
                        Text(url)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Color(nsColor: .controlBackgroundColor))
                            )
                    } else {
                        Text("No active Wi-Fi / LAN IP")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 6) {
                        Button {
                            store.copyServerURL()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: store.copiedFeedback ? "checkmark" : "doc.on.doc")
                                    .font(.system(size: 11, weight: .semibold))
                                Text(store.copiedFeedback ? "Copied!" : "Copy URL")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(store.copiedFeedback ? Color.green.opacity(0.18) : Color.accentColor)
                            )
                            .foregroundStyle(store.copiedFeedback ? Color.green : Color.white)
                        }
                        .buttonStyle(.plain)
                        .disabled(store.serverURLString == nil)

                        Button {
                            store.refreshNetworkAddress()
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .semibold))
                                .padding(7)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(Color(nsColor: .controlBackgroundColor))
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Refresh LAN IP address")
                    }
                }
            }

            Divider()

            HStack(spacing: 8) {
                Image(systemName: store.pinEnabled ? "lock.fill" : "lock.open")
                    .font(.system(size: 12))
                    .foregroundStyle(store.pinEnabled ? Color.accentColor : .secondary)

                Text("4-Digit PIN")
                    .font(.system(size: 12, weight: .medium))

                if store.pinEnabled {
                    Text(store.pinCode)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.accentColor.opacity(0.14))
                        )
                        .foregroundStyle(Color.accentColor)

                    Button {
                        store.regeneratePIN()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Generate a new 4-digit PIN")
                }

                Spacer()

                Toggle("", isOn: $store.pinEnabled)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.55))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )
        )
    }

    private var qrPreview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white)
                .frame(width: 104, height: 104)
                .shadow(color: .black.opacity(0.12), radius: 4, y: 2)

            if let qrImage = store.qrImage {
                Image(nsImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .opacity(store.isServerRunning ? 1.0 : 0.35)
            } else {
                Image(systemName: "wifi.slash")
                    .font(.system(size: 26))
                    .foregroundStyle(.gray)
            }
        }
    }

    // MARK: - Drag & Drop Zone

    private var dropzoneCard: some View {
        VStack(spacing: 6) {
            Image(systemName: isDropTargeted ? "arrow.down.doc.fill" : "square.and.arrow.up.on.square")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(isDropTargeted ? Color.accentColor : .secondary)

            Text(isDropTargeted ? "Release to share over Wi-Fi" : "Drop files here to share")
                .font(.system(size: 12.5, weight: .semibold))

            HStack(spacing: 4) {
                Text("Available immediately on connected devices ·")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                Button("Browse…") {
                    store.pickFilesToShare()
                }
                .buttonStyle(.link)
                .font(.system(size: 11, weight: .semibold))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isDropTargeted ? Color.accentColor.opacity(0.12) : Color(nsColor: .controlBackgroundColor).opacity(0.35))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    isDropTargeted ? Color.accentColor : Color.primary.opacity(0.16),
                    style: StrokeStyle(lineWidth: 1.4, dash: [6, 4])
                )
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleFileDrop(providers: providers)
        }
    }

    // MARK: - Shared / Received Lists

    private var filesSection: some View {
        VStack(spacing: 10) {
            HStack {
                Picker("", selection: $selectedTab) {
                    Text("Shared (\(store.sharedFiles.count))").tag(TransferTab.shared)
                    Text("Received (\(store.receivedFiles.count))").tag(TransferTab.received)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                if selectedTab == .shared && !store.sharedFiles.isEmpty {
                    Button("Clear") {
                        store.clearSharedFiles()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                } else if selectedTab == .received && !store.receivedFiles.isEmpty {
                    Button("Clear") {
                        store.clearReceivedHistory()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                }
            }

            if selectedTab == .shared {
                sharedListView
            } else {
                receivedListView
            }
        }
    }

    private var sharedListView: some View {
        Group {
            if store.sharedFiles.isEmpty {
                emptyListPlaceholder(
                    icon: "tray",
                    text: "No files shared yet. Drop files above to make them downloadable."
                )
            } else {
                VStack(spacing: 6) {
                    ForEach(store.sharedFiles) { file in
                        HStack(spacing: 9) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: file.url.path))
                                .resizable()
                                .frame(width: 24, height: 24)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(file.name)
                                    .font(.system(size: 12, weight: .medium))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Text(FileStorage.formatBytes(file.size))
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer(minLength: 4)

                            Button {
                                store.removeSharedFile(file)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Stop sharing this file")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
                        )
                    }
                }
            }
        }
    }

    private var receivedListView: some View {
        Group {
            if store.receivedFiles.isEmpty {
                emptyListPlaceholder(
                    icon: "arrow.down.circle",
                    text: "Files uploaded from phones or PCs will appear here and save to ~/Downloads/AirBridge."
                )
            } else {
                VStack(spacing: 6) {
                    ForEach(store.receivedFiles) { file in
                        HStack(spacing: 9) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: file.url.path))
                                .resizable()
                                .frame(width: 24, height: 24)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(file.name)
                                    .font(.system(size: 12, weight: .medium))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Text("\(FileStorage.formatBytes(file.size)) · \(file.receivedAt, style: .time)")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer(minLength: 4)

                            Button {
                                store.revealInFinder(file.url)
                            } label: {
                                Image(systemName: "folder")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Show in Finder")

                            Button {
                                store.openFile(file.url)
                            } label: {
                                Image(systemName: "arrow.up.forward.square")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Color.accentColor)
                            }
                            .buttonStyle(.plain)
                            .help("Open file")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
                        )
                    }
                }
            }
        }
    }

    private func emptyListPlaceholder(icon: String, text: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundStyle(.tertiary)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.28))
        )
    }

    // MARK: - Footer

    private var footerSection: some View {
        HStack {
            Button {
                store.openDownloadsFolder()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "folder")
                        .font(.system(size: 11))
                    Text("Downloads/AirBridge")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)

            Spacer()

            Button("Quit AirBridge") {
                onQuit()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    // MARK: - Drop Handling

    private func handleFileDrop(providers: [NSItemProvider]) -> Bool {
        let matching = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !matching.isEmpty else { return false }

        for provider in matching {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let resolvedURL: URL?
                if let data = item as? Data {
                    resolvedURL = URL(dataRepresentation: data, relativeTo: nil)
                } else if let url = item as? URL {
                    resolvedURL = url
                } else if let nsURL = item as? NSURL {
                    resolvedURL = nsURL as URL
                } else {
                    resolvedURL = nil
                }

                guard let fileURL = resolvedURL else { return }
                Task { @MainActor in
                    store.addSharedFiles(urls: [fileURL])
                }
            }
        }

        return true
    }
}
