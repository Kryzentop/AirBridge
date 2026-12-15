import AppKit
import Combine
import Foundation
import UniformTypeIdentifiers

struct SharedFile: Identifiable, Sendable, Equatable {
    let id: UUID
    let url: URL
    let name: String
    let size: Int64
    let mimeType: String
    let addedAt: Date

    var idString: String { id.uuidString.lowercased() }
}

struct ReceivedFile: Identifiable, Sendable, Equatable {
    let id: UUID
    let url: URL
    let name: String
    let size: Int64
    let receivedAt: Date
}

struct SharedFileDTO: Codable, Sendable {
    let id: String
    let name: String
    let size: Int64
    let mime: String
}

struct ServerStateSnapshot: Sendable {
    let deviceName: String
    let pinEnabled: Bool
    let pinCode: String
    let sharedFiles: [SharedFile]
    let sharedFilesByID: [String: SharedFile]
}

/// Thread-safe bridge allowing `LocalHTTPServer` on background queues to read current state
/// without hopping to `@MainActor` for every incoming HTTP request.
final class ServerStateBridge: @unchecked Sendable {
    private let lock = NSLock()
    private var snapshot: ServerStateSnapshot

    init(deviceName: String, pinEnabled: Bool, pinCode: String, sharedFiles: [SharedFile]) {
        let lookup = Dictionary(uniqueKeysWithValues: sharedFiles.map { ($0.idString, $0) })
        self.snapshot = ServerStateSnapshot(
            deviceName: deviceName,
            pinEnabled: pinEnabled,
            pinCode: pinCode,
            sharedFiles: sharedFiles,
            sharedFilesByID: lookup
        )
    }

    func update(pinEnabled: Bool, pinCode: String, sharedFiles: [SharedFile]) {
        let lookup = Dictionary(uniqueKeysWithValues: sharedFiles.map { ($0.idString, $0) })
        lock.lock()
        let deviceName = snapshot.deviceName
        snapshot = ServerStateSnapshot(
            deviceName: deviceName,
            pinEnabled: pinEnabled,
            pinCode: pinCode,
            sharedFiles: sharedFiles,
            sharedFilesByID: lookup
        )
        lock.unlock()
    }

    func currentSnapshot() -> ServerStateSnapshot {
        lock.lock()
        let copy = snapshot
        lock.unlock()
        return copy
    }

    func isAuthorized(pin suppliedPin: String?) -> Bool {
        let current = currentSnapshot()
        guard current.pinEnabled else { return true }
        guard let supplied = suppliedPin else { return false }
        return constantTimeEquals(supplied, current.pinCode)
    }

    func sharedFile(forID rawID: String) -> SharedFile? {
        let normalized = rawID.lowercased()
        let current = currentSnapshot()
        return current.sharedFilesByID[normalized]
    }

    private func constantTimeEquals(_ lhs: String, _ rhs: String) -> Bool {
        let a = Array(lhs.utf8)
        let b = Array(rhs.utf8)
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<a.count {
            diff |= a[i] ^ b[i]
        }
        return diff == 0
    }
}

enum FileStorage {
    static var downloadsDirectoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Downloads", isDirectory: true)
            .appendingPathComponent("AirBridge", isDirectory: true)
    }

    static func ensureDownloadsDirectory() throws -> URL {
        let dir = downloadsDirectoryURL
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Aggressively sanitizes client-provided filenames to prevent path traversal or invalid filesystem names.
    static func sanitizeFilename(_ rawHeaderValue: String?) -> String {
        let raw = (rawHeaderValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let decoded = raw.removingPercentEncoding ?? raw

        // Strip any Unix or Windows path segments so only the final leaf filename remains.
        let segments = decoded.split(whereSeparator: { $0 == "/" || $0 == "\\" })
        let leaf = segments.last.map(String.init) ?? ""

        // Strip control characters, NUL bytes, and reserved characters.
        var cleanedScalars: [UnicodeScalar] = []
        cleanedScalars.reserveCapacity(leaf.unicodeScalars.count)
        for scalar in leaf.unicodeScalars {
            let val = scalar.value
            if val < 0x20 || val == 0x7F { continue }
            if scalar == "/" || scalar == "\\" || scalar == ":" { continue }
            cleanedScalars.append(scalar)
        }

        var candidate = String(String.UnicodeScalarView(cleanedScalars))
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Prevent hidden files, "." or ".."
        while candidate.hasPrefix(".") {
            candidate.removeFirst()
        }
        candidate = candidate.trimmingCharacters(in: .whitespacesAndNewlines)

        if candidate.isEmpty || candidate == "." || candidate == ".." {
            let stamp = Int(Date().timeIntervalSince1970)
            return "upload-\(stamp).bin"
        }

        // Enforce a safe filename length while keeping the extension intact.
        let maxLength = 200
        if candidate.count > maxLength {
            let ns = candidate as NSString
            let ext = ns.pathExtension
            let base = ns.deletingPathExtension
            if !ext.isEmpty && ext.count < 24 {
                let keepCount = max(1, maxLength - ext.count - 1)
                candidate = String(base.prefix(keepCount)) + "." + ext
            } else {
                candidate = String(candidate.prefix(maxLength))
            }
        }

        return candidate
    }

    /// Creates a hidden temporary staging file inside the destination folder so the final move is atomic.
    static func createTempUploadURL(in directory: URL) throws -> URL {
        let tempName = ".airbridge-tmp-\(UUID().uuidString).part"
        let tempURL = directory.appendingPathComponent(tempName, isDirectory: false)
        guard FileManager.default.createFile(atPath: tempURL.path, contents: nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return tempURL
    }

    /// Computes a collision-free destination URL guaranteed to stay strictly inside `directory`.
    static func uniqueDestinationURL(in directory: URL, sanitizedFilename: String) throws -> URL {
        let baseStandardized = directory.standardizedFileURL.path
        let nsName = sanitizedFilename as NSString
        let ext = nsName.pathExtension
        let stem = ext.isEmpty ? sanitizedFilename : nsName.deletingPathExtension

        let fm = FileManager.default
        for attempt in 0..<10_000 {
            let candidateName: String
            if attempt == 0 {
                candidateName = sanitizedFilename
            } else if ext.isEmpty {
                candidateName = "\(stem) (\(attempt))"
            } else {
                candidateName = "\(stem) (\(attempt)).\(ext)"
            }

            let candidateURL = directory.appendingPathComponent(candidateName, isDirectory: false)
            let resolvedPath = candidateURL.standardizedFileURL.path
            guard resolvedPath.hasPrefix(baseStandardized + "/") else {
                throw CocoaError(.fileWriteNoPermission)
            }

            if !fm.fileExists(atPath: resolvedPath) {
                return candidateURL
            }
        }

        let fallback = directory.appendingPathComponent("\(UUID().uuidString)-\(sanitizedFilename)", isDirectory: false)
        return fallback
    }

    static func mimeType(for url: URL) -> String {
        let ext = url.pathExtension
        if !ext.isEmpty, let type = UTType(filenameExtension: ext), let mime = type.preferredMIMEType {
            return mime
        }
        return "application/octet-stream"
    }

    static func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

@MainActor
final class TransferStore: ObservableObject {
    @Published private(set) var sharedFiles: [SharedFile] = []
    @Published private(set) var receivedFiles: [ReceivedFile] = []
    @Published private(set) var isServerRunning: Bool = false
    @Published private(set) var isStarting: Bool = false
    @Published private(set) var localIP: String?
    @Published var port: UInt16 = 8765
    @Published var pinEnabled: Bool = false {
        didSet {
            if pinEnabled && pinCode.count != 4 {
                pinCode = Self.generateRandomPIN()
            }
            syncBridge()
        }
    }
    @Published private(set) var pinCode: String
    @Published var errorMessage: String?
    @Published private(set) var qrImage: NSImage?
    @Published private(set) var copiedFeedback: Bool = false

    let deviceName: String
    let stateBridge: ServerStateBridge

    private var server: LocalHTTPServer?
    private var copiedResetTask: Task<Void, Never>?

    init() {
        let initialPIN = Self.generateRandomPIN()
        let hostName = NetworkUtils.deviceName()
        self.pinCode = initialPIN
        self.deviceName = hostName
        self.stateBridge = ServerStateBridge(
            deviceName: hostName,
            pinEnabled: false,
            pinCode: initialPIN,
            sharedFiles: []
        )
        self.localIP = NetworkUtils.localIPv4Address()
        refreshQRCode()
    }

    var serverURLString: String? {
        guard let ip = localIP, !ip.isEmpty else { return nil }
        return "http://\(ip):\(port)"
    }

    func startServer() {
        guard !isServerRunning && !isStarting else { return }
        errorMessage = nil
        isStarting = true
        refreshNetworkAddress()

        let httpServer = LocalHTTPServer(
            port: port,
            stateBridge: stateBridge,
            onFileReceived: { [weak self] url, name, size in
                Task { @MainActor [weak self] in
                    self?.recordReceivedFile(url: url, name: name, size: size)
                }
            },
            onStateChange: { [weak self] state in
                Task { @MainActor [weak self] in
                    self?.handleServerState(state)
                }
            }
        )

        self.server = httpServer
        do {
            try httpServer.start()
        } catch {
            self.server = nil
            self.isStarting = false
            self.isServerRunning = false
            self.errorMessage = "Could not start server on port \(port): \(error.localizedDescription)"
        }
    }

    func stopServer() {
        server?.stop()
        server = nil
        isStarting = false
        isServerRunning = false
    }

    func toggleServer() {
        if isServerRunning || isStarting {
            stopServer()
        } else {
            startServer()
        }
    }

    func refreshNetworkAddress() {
        localIP = NetworkUtils.localIPv4Address()
        refreshQRCode()
    }

    func regeneratePIN() {
        pinCode = Self.generateRandomPIN()
        syncBridge()
    }

    func addSharedFiles(urls: [URL]) {
        var addedAny = false
        var skippedFolders = 0
        let fm = FileManager.default

        for rawURL in urls {
            let url = rawURL.standardizedFileURL
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                skippedFolders += 1
                continue
            }

            // Avoid duplicate entries for the exact same file path
            if sharedFiles.contains(where: { $0.url.standardizedFileURL == url }) {
                continue
            }

            let attrs = try? fm.attributesOfItem(atPath: url.path)
            let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            let mime = FileStorage.mimeType(for: url)
            let file = SharedFile(
                id: UUID(),
                url: url,
                name: url.lastPathComponent,
                size: size,
                mimeType: mime,
                addedAt: Date()
            )
            sharedFiles.insert(file, at: 0)
            addedAny = true
        }

        if skippedFolders > 0 && !addedAny {
            errorMessage = "Folders cannot be shared directly yet. Zip a folder or drop individual files."
        } else if addedAny {
            errorMessage = nil
            syncBridge()
        }
    }

    func removeSharedFile(_ file: SharedFile) {
        sharedFiles.removeAll { $0.id == file.id }
        syncBridge()
    }

    func clearSharedFiles() {
        sharedFiles.removeAll()
        syncBridge()
    }

    func clearReceivedHistory() {
        receivedFiles.removeAll()
    }

    func recordReceivedFile(url: URL, name: String, size: Int64) {
        let item = ReceivedFile(
            id: UUID(),
            url: url,
            name: name,
            size: size,
            receivedAt: Date()
        )
        receivedFiles.insert(item, at: 0)
        if receivedFiles.count > 100 {
            receivedFiles = Array(receivedFiles.prefix(100))
        }
    }

    func copyServerURL() {
        guard let urlString = serverURLString else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(urlString, forType: .string)

        copiedFeedback = true
        copiedResetTask?.cancel()
        copiedResetTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.8))
            guard !Task.isCancelled else { return }
            self?.copiedFeedback = false
        }
    }

    func pickFilesToShare() {
        let panel = NSOpenPanel()
        panel.title = "Select Files to Share via AirBridge"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK {
            addSharedFiles(urls: panel.urls)
        }
    }

    func openDownloadsFolder() {
        do {
            let dir = try FileStorage.ensureDownloadsDirectory()
            NSWorkspace.shared.open(dir)
        } catch {
            errorMessage = "Unable to open downloads folder: \(error.localizedDescription)"
        }
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func openFile(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    private func handleServerState(_ state: LocalHTTPServer.ServerEvent) {
        switch state {
        case .ready(let boundPort):
            port = boundPort
            isStarting = false
            isServerRunning = true
            errorMessage = nil
            refreshNetworkAddress()
        case .failed(let message):
            isStarting = false
            isServerRunning = false
            server = nil
            errorMessage = message
        case .stopped:
            isStarting = false
            isServerRunning = false
        }
    }

    private func syncBridge() {
        stateBridge.update(pinEnabled: pinEnabled, pinCode: pinCode, sharedFiles: sharedFiles)
    }

    private func refreshQRCode() {
        if let urlString = serverURLString {
            qrImage = QRCodeGenerator.generate(from: urlString, pointSize: 164, scaleFactor: 2.0)
        } else {
            qrImage = nil
        }
    }

    private static func generateRandomPIN() -> String {
        String(format: "%04d", Int.random(in: 0...9999))
    }
}
