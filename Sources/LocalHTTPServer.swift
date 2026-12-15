import Foundation
import Network

final class LocalHTTPServer: @unchecked Sendable {
    enum ServerEvent: Sendable {
        case ready(port: UInt16)
        case failed(String)
        case stopped
    }

    private let requestedPort: UInt16
    private let stateBridge: ServerStateBridge
    private let onFileReceived: @Sendable (URL, String, Int64) -> Void
    private let onStateChange: @Sendable (ServerEvent) -> Void

    private let listenerQueue = DispatchQueue(label: "dev.kryzentop.airbridge.listener", qos: .userInitiated)
    private var listener: NWListener?
    private var handlers: [ObjectIdentifier: HTTPConnectionHandler] = [:]
    private var isStopped = false

    init(
        port: UInt16,
        stateBridge: ServerStateBridge,
        onFileReceived: @escaping @Sendable (URL, String, Int64) -> Void,
        onStateChange: @escaping @Sendable (ServerEvent) -> Void
    ) {
        self.requestedPort = port
        self.stateBridge = stateBridge
        self.onFileReceived = onFileReceived
        self.onStateChange = onStateChange
    }

    func start() throws {
        guard let nwPort = NWEndpoint.Port(rawValue: requestedPort) else {
            throw NSError(
                domain: "dev.kryzentop.airbridge",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Invalid port \(requestedPort)"]
            )
        }

        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.includePeerToPeer = true

        let newListener = try NWListener(using: parameters, on: nwPort)

        newListener.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                let actualPort = newListener.port?.rawValue ?? self.requestedPort
                self.onStateChange(.ready(port: actualPort))
            case .failed(let error):
                self.stopInternal(notifyStopped: false)
                self.onStateChange(.failed("Server error: \(error.localizedDescription)"))
            case .cancelled:
                if !self.isStopped {
                    self.isStopped = true
                    self.onStateChange(.stopped)
                }
            default:
                break
            }
        }

        newListener.newConnectionHandler = { [weak self] connection in
            guard let self else {
                connection.cancel()
                return
            }
            self.acceptConnection(connection)
        }

        listenerQueue.async { [weak self] in
            guard let self else { return }
            self.isStopped = false
            self.listener = newListener
            newListener.start(queue: self.listenerQueue)
        }
    }

    func stop() {
        listenerQueue.async { [weak self] in
            self?.stopInternal(notifyStopped: true)
        }
    }

    private func stopInternal(notifyStopped: Bool) {
        guard !isStopped else { return }
        isStopped = true

        listener?.stateUpdateHandler = nil
        listener?.newConnectionHandler = nil
        listener?.cancel()
        listener = nil

        let currentHandlers = Array(handlers.values)
        handlers.removeAll()
        for handler in currentHandlers {
            handler.cancel()
        }

        if notifyStopped {
            onStateChange(.stopped)
        }
    }

    private func acceptConnection(_ connection: NWConnection) {
        let handler = HTTPConnectionHandler(
            connection: connection,
            stateBridge: stateBridge,
            onFileReceived: onFileReceived
        )
        let id = ObjectIdentifier(handler)
        handlers[id] = handler

        handler.start { [weak self] in
            guard let self else { return }
            self.listenerQueue.async {
                self.handlers.removeValue(forKey: id)
            }
        }
    }
}

// MARK: - Per-Connection HTTP/1.1 Handler

private final class HTTPConnectionHandler: @unchecked Sendable {
    private static let maxHeaderBytes = 65_536
    private static let streamChunkSize = 262_144
    private static let headerDelimiter = Data([13, 10, 13, 10]) // \r\n\r\n

    private struct ParsedRequest {
        let method: String
        let path: String
        let queryParams: [String: String]
        let headers: [String: String]
    }

    private struct InfoResponse: Codable {
        let name: String
        let pinRequired: Bool
    }

    private struct UploadResponse: Codable {
        let ok: Bool
        let name: String
        let size: Int64
    }

    private struct ErrorResponse: Codable {
        let error: String
    }

    private let connection: NWConnection
    private let stateBridge: ServerStateBridge
    private let onFileReceived: @Sendable (URL, String, Int64) -> Void
    private let queue: DispatchQueue

    private var onClose: (@Sendable () -> Void)?
    private var headerBuffer = Data()
    private var isClosed = false

    // Upload streaming state (mutated only on `queue`)
    private var uploadTempURL: URL?
    private var uploadFileHandle: FileHandle?
    private var uploadSanitizedName: String = ""
    private var uploadExpectedBytes: Int64 = 0
    private var uploadReceivedBytes: Int64 = 0

    // Download streaming state (mutated only on `queue`)
    private var downloadFileHandle: FileHandle?

    init(
        connection: NWConnection,
        stateBridge: ServerStateBridge,
        onFileReceived: @escaping @Sendable (URL, String, Int64) -> Void
    ) {
        self.connection = connection
        self.stateBridge = stateBridge
        self.onFileReceived = onFileReceived
        self.queue = DispatchQueue(
            label: "dev.kryzentop.airbridge.conn.\(UUID().uuidString.prefix(8))",
            qos: .userInitiated
        )
    }

    func start(onClose: @escaping @Sendable () -> Void) {
        queue.async { [weak self] in
            guard let self else { return }
            self.onClose = onClose
            self.connection.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .failed, .cancelled:
                    self.cleanupAndClose()
                default:
                    break
                }
            }
            self.connection.start(queue: self.queue)
            self.receiveHeaderChunk()
        }
    }

    func cancel() {
        queue.async { [weak self] in
            self?.cleanupAndClose()
        }
    }

    // MARK: - Reading Request Headers

    private func receiveHeaderChunk() {
        guard !isClosed else { return }
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, isComplete, error in
            guard let self, !self.isClosed else { return }

            if error != nil {
                self.cleanupAndClose()
                return
            }

            if let data, !data.isEmpty {
                self.headerBuffer.append(data)
            }

            if let delimiterRange = self.headerBuffer.range(of: Self.headerDelimiter) {
                let headerData = self.headerBuffer.subdata(in: 0..<delimiterRange.lowerBound)
                let initialBody = self.headerBuffer.subdata(in: delimiterRange.upperBound..<self.headerBuffer.endIndex)
                self.headerBuffer.removeAll(keepingCapacity: false)

                guard let request = self.parseRequestHead(headerData) else {
                    self.sendJSONError(status: 400, reason: "Bad Request", message: "Malformed HTTP request")
                    return
                }
                self.route(request: request, initialBody: initialBody)
                return
            }

            if self.headerBuffer.count > Self.maxHeaderBytes {
                self.sendJSONError(status: 431, reason: "Request Header Fields Too Large", message: "HTTP headers too large")
                return
            }

            if isComplete {
                self.cleanupAndClose()
                return
            }

            self.receiveHeaderChunk()
        }
    }

    private func parseRequestHead(_ data: Data) -> ParsedRequest? {
        guard let headString = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1) else {
            return nil
        }

        let lines = headString.components(separatedBy: "\r\n")
        guard let requestLine = lines.first, !requestLine.isEmpty else {
            return nil
        }

        let parts = requestLine.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
        guard parts.count >= 2 else { return nil }

        let method = String(parts[0]).uppercased()
        let rawTarget = String(parts[1])

        let pathPart: String
        let queryPart: String
        if let qIndex = rawTarget.firstIndex(of: "?") {
            pathPart = String(rawTarget[..<qIndex])
            queryPart = String(rawTarget[rawTarget.index(after: qIndex)...])
        } else {
            pathPart = rawTarget
            queryPart = ""
        }

        let queryParams = parseQueryString(queryPart)

        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            if !key.isEmpty {
                headers[key] = value
            }
        }

        return ParsedRequest(
            method: method,
            path: pathPart,
            queryParams: queryParams,
            headers: headers
        )
    }

    private func parseQueryString(_ query: String) -> [String: String] {
        guard !query.isEmpty else { return [:] }
        var result: [String: String] = [:]
        for pair in query.split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1)
            guard let rawKey = kv.first else { continue }
            let key = String(rawKey).removingPercentEncoding ?? String(rawKey)
            let rawVal = kv.count > 1 ? String(kv[1]) : ""
            let val = rawVal.replacingOccurrences(of: "+", with: " ").removingPercentEncoding ?? rawVal
            result[key] = val
        }
        return result
    }

    // MARK: - Routing

    private func route(request: ParsedRequest, initialBody: Data) {
        let suppliedPin = request.headers["x-pin"] ?? request.queryParams["pin"]

        switch (request.method, request.path) {
        case ("OPTIONS", _):
            sendEmptyResponse(status: 204, reason: "No Content", extraHeaders: [
                "Allow": "GET, POST, HEAD, OPTIONS"
            ])

        case ("GET", "/"), ("GET", "/index.html"):
            let body = Data(WebUI.html.utf8)
            sendDataResponse(
                status: 200,
                reason: "OK",
                contentType: "text/html; charset=utf-8",
                body: body
            )

        case ("GET", "/api/info"):
            let snapshot = stateBridge.currentSnapshot()
            let payload = InfoResponse(name: snapshot.deviceName, pinRequired: snapshot.pinEnabled)
            sendJSON(status: 200, reason: "OK", value: payload)

        case ("GET", "/api/files"):
            guard stateBridge.isAuthorized(pin: suppliedPin) else {
                sendJSONError(status: 401, reason: "Unauthorized", message: "PIN required")
                return
            }
            let snapshot = stateBridge.currentSnapshot()
            let list = snapshot.sharedFiles.map {
                SharedFileDTO(id: $0.idString, name: $0.name, size: $0.size, mime: $0.mimeType)
            }
            sendJSON(status: 200, reason: "OK", value: list)

        case ("POST", "/api/upload"):
            guard stateBridge.isAuthorized(pin: suppliedPin) else {
                sendJSONError(status: 401, reason: "Unauthorized", message: "PIN required")
                return
            }
            handleUpload(request: request, initialBody: initialBody)

        default:
            if (request.method == "GET" || request.method == "HEAD"),
               request.path.hasPrefix("/files/") {
                guard stateBridge.isAuthorized(pin: suppliedPin) else {
                    sendJSONError(status: 401, reason: "Unauthorized", message: "PIN required")
                    return
                }
                let rawID = String(request.path.dropFirst("/files/".count))
                let fileID = rawID.removingPercentEncoding ?? rawID
                handleDownload(fileID: fileID, headOnly: request.method == "HEAD")
                return
            }

            sendJSONError(status: 404, reason: "Not Found", message: "Endpoint not found")
        }
    }

    // MARK: - Streaming Download (`GET /files/:id`)

    private func handleDownload(fileID: String, headOnly: Bool) {
        guard let shared = stateBridge.sharedFile(forID: fileID) else {
            sendJSONError(status: 404, reason: "Not Found", message: "File not found")
            return
        }

        let fm = FileManager.default
        guard fm.isReadableFile(atPath: shared.url.path),
              let attrs = try? fm.attributesOfItem(atPath: shared.url.path),
              let fileSize = (attrs[.size] as? NSNumber)?.int64Value else {
            sendJSONError(status: 404, reason: "Not Found", message: "File is no longer available on disk")
            return
        }

        let handle: FileHandle?
        if headOnly {
            handle = nil
        } else {
            do {
                handle = try FileHandle(forReadingFrom: shared.url)
            } catch {
                sendJSONError(status: 500, reason: "Internal Server Error", message: "Unable to open file")
                return
            }
        }

        self.downloadFileHandle = handle

        let disposition = buildContentDisposition(filename: shared.name)
        var headerText = "HTTP/1.1 200 OK\r\n"
        headerText += "Content-Type: \(shared.mimeType)\r\n"
        headerText += "Content-Length: \(fileSize)\r\n"
        headerText += "Content-Disposition: \(disposition)\r\n"
        headerText += "Cache-Control: no-store\r\n"
        headerText += "Connection: close\r\n"
        headerText += "\r\n"

        let headerData = Data(headerText.utf8)
        connection.send(content: headerData, completion: .contentProcessed { [weak self] error in
            guard let self, !self.isClosed else { return }
            if error != nil || headOnly {
                self.cleanupAndClose()
                return
            }
            self.streamNextDownloadChunk()
        })
    }

    private func streamNextDownloadChunk() {
        guard !isClosed, let handle = downloadFileHandle else {
            cleanupAndClose()
            return
        }

        do {
            guard let chunk = try handle.read(upToCount: Self.streamChunkSize), !chunk.isEmpty else {
                // EOF reached cleanly
                cleanupAndClose()
                return
            }
            connection.send(content: chunk, completion: .contentProcessed { [weak self] error in
                guard let self, !self.isClosed else { return }
                if error != nil {
                    self.cleanupAndClose()
                    return
                }
                self.streamNextDownloadChunk()
            })
        } catch {
            cleanupAndClose()
        }
    }

    // MARK: - Streaming Upload (`POST /api/upload`)

    private func handleUpload(request: ParsedRequest, initialBody: Data) {
        guard let lengthHeader = request.headers["content-length"],
              let expectedLength = Int64(lengthHeader),
              expectedLength >= 0 else {
            sendJSONError(status: 411, reason: "Length Required", message: "Valid Content-Length header is required")
            return
        }

        let rawFilename = request.headers["x-filename"] ?? request.queryParams["filename"]
        let sanitizedName = FileStorage.sanitizeFilename(rawFilename)

        do {
            let dir = try FileStorage.ensureDownloadsDirectory()
            let tempURL = try FileStorage.createTempUploadURL(in: dir)
            let handle = try FileHandle(forWritingTo: tempURL)

            self.uploadTempURL = tempURL
            self.uploadFileHandle = handle
            self.uploadSanitizedName = sanitizedName
            self.uploadExpectedBytes = expectedLength
            self.uploadReceivedBytes = 0

            if let expect = request.headers["expect"]?.lowercased(), expect.contains("100-continue") {
                let continueData = Data("HTTP/1.1 100 Continue\r\n\r\n".utf8)
                connection.send(content: continueData, completion: .contentProcessed { [weak self] error in
                    guard let self, !self.isClosed else { return }
                    if error != nil {
                        self.cleanupAndClose()
                        return
                    }
                    self.consumeUploadChunk(initialBody)
                })
            } else {
                consumeUploadChunk(initialBody)
            }
        } catch {
            sendJSONError(status: 500, reason: "Internal Server Error", message: "Failed to prepare upload storage")
        }
    }

    private func consumeUploadChunk(_ data: Data) {
        guard !isClosed, let handle = uploadFileHandle else { return }

        if !data.isEmpty {
            let remaining = uploadExpectedBytes - uploadReceivedBytes
            if remaining > 0 {
                let sliceLength = Int(min(Int64(data.count), remaining))
                let slice = sliceLength == data.count ? data : data.prefix(sliceLength)
                do {
                    try handle.write(contentsOf: slice)
                    uploadReceivedBytes += Int64(slice.count)
                } catch {
                    sendJSONError(status: 500, reason: "Internal Server Error", message: "Disk write error")
                    return
                }
            }
        }

        if uploadReceivedBytes >= uploadExpectedBytes {
            finalizeUpload()
            return
        }

        connection.receive(minimumIncompleteLength: 1, maximumLength: Self.streamChunkSize) { [weak self] chunk, _, isComplete, error in
            guard let self, !self.isClosed else { return }

            if error != nil {
                self.cleanupAndClose()
                return
            }

            if let chunk, !chunk.isEmpty {
                self.consumeUploadChunk(chunk)
                return
            }

            if isComplete {
                if self.uploadReceivedBytes >= self.uploadExpectedBytes {
                    self.finalizeUpload()
                } else {
                    self.sendJSONError(status: 400, reason: "Bad Request", message: "Upload ended before Content-Length was received")
                }
                return
            }

            self.consumeUploadChunk(Data())
        }
    }

    private func finalizeUpload() {
        guard let tempURL = uploadTempURL else {
            sendJSONError(status: 500, reason: "Internal Server Error", message: "Missing upload file")
            return
        }

        do {
            try uploadFileHandle?.close()
            uploadFileHandle = nil

            let dir = try FileStorage.ensureDownloadsDirectory()
            let finalURL = try FileStorage.uniqueDestinationURL(in: dir, sanitizedFilename: uploadSanitizedName)
            try FileManager.default.moveItem(at: tempURL, to: finalURL)
            uploadTempURL = nil

            let finalName = finalURL.lastPathComponent
            let totalBytes = uploadReceivedBytes
            onFileReceived(finalURL, finalName, totalBytes)

            let payload = UploadResponse(ok: true, name: finalName, size: totalBytes)
            sendJSON(status: 200, reason: "OK", value: payload)
        } catch {
            sendJSONError(status: 500, reason: "Internal Server Error", message: "Failed to save uploaded file")
        }
    }

    // MARK: - Response Helpers

    private func sendJSON<T: Encodable>(status: Int, reason: String, value: T) {
        let encoder = JSONEncoder()
        let body = (try? encoder.encode(value)) ?? Data("{}".utf8)
        sendDataResponse(status: status, reason: reason, contentType: "application/json; charset=utf-8", body: body)
    }

    private func sendJSONError(status: Int, reason: String, message: String) {
        sendJSON(status: status, reason: reason, value: ErrorResponse(error: message))
    }

    private func sendEmptyResponse(status: Int, reason: String, extraHeaders: [String: String] = [:]) {
        var headerText = "HTTP/1.1 \(status) \(reason)\r\n"
        headerText += "Content-Length: 0\r\n"
        headerText += "Cache-Control: no-store\r\n"
        for (key, value) in extraHeaders {
            headerText += "\(key): \(value)\r\n"
        }
        headerText += "Connection: close\r\n\r\n"

        connection.send(content: Data(headerText.utf8), completion: .contentProcessed { [weak self] _ in
            self?.cleanupAndClose()
        })
    }

    private func sendDataResponse(status: Int, reason: String, contentType: String, body: Data) {
        var headerText = "HTTP/1.1 \(status) \(reason)\r\n"
        headerText += "Content-Type: \(contentType)\r\n"
        headerText += "Content-Length: \(body.count)\r\n"
        headerText += "Cache-Control: no-store\r\n"
        headerText += "Connection: close\r\n"
        headerText += "\r\n"

        var responseData = Data(headerText.utf8)
        responseData.append(body)

        connection.send(content: responseData, completion: .contentProcessed { [weak self] _ in
            self?.cleanupAndClose()
        })
    }

    private func buildContentDisposition(filename: String) -> String {
        let asciiSafe = String(filename.unicodeScalars.map { scalar -> Character in
            let v = scalar.value
            if v >= 0x20 && v <= 0x7E && scalar != "\"" && scalar != "\\" && scalar != ";" {
                return Character(scalar)
            }
            return "_"
        })

        let rfc5987 = percentEncodeRFC5987(filename)
        return "attachment; filename=\"\(asciiSafe)\"; filename*=UTF-8''\(rfc5987)"
    }

    private func percentEncodeRFC5987(_ string: String) -> String {
        var output = ""
        output.reserveCapacity(string.utf8.count)
        for byte in string.utf8 {
            let isUnreserved =
                (byte >= 0x41 && byte <= 0x5A) || // A-Z
                (byte >= 0x61 && byte <= 0x7A) || // a-z
                (byte >= 0x30 && byte <= 0x39) || // 0-9
                byte == 0x2D || byte == 0x2E || byte == 0x5F || byte == 0x7E // - . _ ~
            if isUnreserved {
                output.append(Character(UnicodeScalar(byte)))
            } else {
                output.append(String(format: "%%%02X", byte))
            }
        }
        return output
    }

    // MARK: - Cleanup

    private func cleanupAndClose() {
        guard !isClosed else { return }
        isClosed = true

        if let handle = downloadFileHandle {
            try? handle.close()
            downloadFileHandle = nil
        }

        if let handle = uploadFileHandle {
            try? handle.close()
            uploadFileHandle = nil
        }

        if let tempURL = uploadTempURL {
            try? FileManager.default.removeItem(at: tempURL)
            uploadTempURL = nil
        }

        connection.stateUpdateHandler = nil
        connection.cancel()

        let callback = onClose
        onClose = nil
        callback?()
    }
}
