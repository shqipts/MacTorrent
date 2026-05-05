import Foundation

struct TransmissionMapper {
    static func torrentStatus(from dictionary: [String: Any]) throws -> TorrentStatus {
        let idInt = int(dictionary["id"]) ?? 0
        let progress = double(dictionary["percentDone"]) ?? 0
        let totalSize = int64(dictionary["totalSize"]) ?? 0
        let downloaded = int64(dictionary["downloadedEver"]) ?? Int64(Double(totalSize) * progress)
        let savePath = URL(fileURLWithPath: string(dictionary["downloadDir"]) ?? NSHomeDirectory())
        let doneDateValue = int(dictionary["doneDate"]) ?? 0
        let filesRaw = dictionary["files"] as? [[String: Any]] ?? []
        let fileStatsRaw = dictionary["fileStats"] as? [[String: Any]] ?? []

        let files: [TorrentFileEntry] = filesRaw.enumerated().map { index, file in
            let size = int64(file["length"]) ?? 0
            let completed = int64(file["bytesCompleted"]) ?? 0
            let stat = fileStatsRaw.indices.contains(index) ? fileStatsRaw[index] : [:]
            let wanted = bool(stat["wanted"]) ?? true
            let priorityValue = int(stat["priority"]) ?? 0
            let priority: FilePriority = wanted ? priority(fromTransmission: priorityValue) : .dontDownload
            return TorrentFileEntry(
                id: index,
                path: string(file["name"]) ?? "File \(index + 1)",
                size: size,
                progress: size > 0 ? min(1, Double(completed) / Double(size)) : 0,
                priority: priority
            )
        }

        let peersRaw = dictionary["peers"] as? [[String: Any]] ?? []
        let peers = peersRaw.map { peer in
            TorrentPeer(
                ipAddress: string(peer["address"]) ?? "—",
                clientName: string(peer["clientName"]) ?? "Unknown",
                country: "—",
                downloadSpeed: int64(peer["rateToClient"]) ?? 0,
                uploadSpeed: int64(peer["rateToPeer"]) ?? 0,
                progress: double(peer["progress"]) ?? 0
            )
        }

        let trackersRaw = dictionary["trackerStats"] as? [[String: Any]] ?? []
        let trackers = trackersRaw.map { tracker in
            TorrentTracker(
                url: string(tracker["announce"]) ?? string(tracker["scrape"]) ?? "Tracker",
                status: string(tracker["lastAnnounceResult"])?.isEmpty == false ? string(tracker["lastAnnounceResult"])! : "Queued",
                lastAnnounce: dateFromEpoch(tracker["lastAnnounceTime"]),
                nextAnnounce: dateFromEpoch(tracker["nextAnnounceTime"]),
                seeders: int(tracker["seederCount"]),
                leechers: int(tracker["leecherCount"])
            )
        }

        let statusKind = status(fromTransmission: int(dictionary["status"]) ?? 0, progress: progress, metadata: double(dictionary["metadataPercentComplete"]) ?? 1, error: string(dictionary["errorString"]))
        let errorString = string(dictionary["errorString"]) ?? ""
        let logs: [TorrentLogEntry] = errorString.isEmpty ? [] : [TorrentLogEntry(date: Date(), level: "Error", message: errorString)]

        return TorrentStatus(
            id: TorrentID(uuidString: deterministicUUIDString(from: idInt)) ?? UUID(),
            name: string(dictionary["name"]) ?? "Torrent \(idInt)",
            savePath: savePath,
            hash: string(dictionary["hashString"]) ?? "",
            createdBy: string(dictionary["creator"]) ?? "Transmission",
            progress: progress,
            downloadSpeed: int64(dictionary["rateDownload"]) ?? 0,
            uploadSpeed: int64(dictionary["rateUpload"]) ?? 0,
            eta: (int(dictionary["eta"]) ?? -1) > 0 ? TimeInterval(int(dictionary["eta"]) ?? 0) : nil,
            status: statusKind,
            ratio: double(dictionary["uploadRatio"]) ?? 0,
            totalSize: totalSize,
            downloadedSize: downloaded,
            seeders: trackers.compactMap(\.seeders).max() ?? 0,
            peers: int(dictionary["peersConnected"]) ?? peers.count,
            availability: double(dictionary["desiredAvailable"]) ?? 0,
            addedDate: dateFromEpoch(dictionary["addedDate"]) ?? Date(),
            completedDate: doneDateValue > 0 ? Date(timeIntervalSince1970: TimeInterval(doneDateValue)) : nil,
            sequentialDownload: bool(dictionary["sequentialDownload"]) ?? bool(dictionary["sequential-download"]) ?? false,
            files: files,
            peerList: peers,
            trackers: trackers,
            logs: logs
        )
    }

    static func transmissionID(from id: TorrentID) -> Int? {
        let text = id.uuidString.replacingOccurrences(of: "-", with: "")
        guard text.hasPrefix("000000000000000000000000") else { return nil }
        return Int(text.suffix(8), radix: 16)
    }

    static func deterministicUUIDString(from transmissionID: Int) -> String {
        String(format: "00000000-0000-0000-0000-%012x", transmissionID)
    }

    private static func priority(fromTransmission value: Int) -> FilePriority {
        switch value {
        case ...(-1): return .low
        case 1...: return .high
        default: return .normal
        }
    }

    static func transmissionPriority(_ priority: FilePriority) -> Int {
        switch priority {
        case .low: return -1
        case .normal, .dontDownload: return 0
        case .high: return 1
        }
    }

    private static func status(fromTransmission value: Int, progress: Double, metadata: Double, error: String?) -> TorrentStatusKind {
        if let error, !error.isEmpty { return .error }
        if metadata < 1 { return .downloadingMetadata }
        switch value {
        case 0: return progress >= 1 ? .completed : .paused
        case 1, 2: return .checking
        case 3: return .queued
        case 4: return .downloading
        case 5: return .queued
        case 6: return .seeding
        default: return progress >= 1 ? .completed : .paused
        }
    }

    private static func string(_ value: Any?) -> String? { value as? String }
    private static func bool(_ value: Any?) -> Bool? {
        if let value = value as? Bool { return value }
        if let value = value as? NSNumber { return value.boolValue }
        return nil
    }
    private static func int(_ value: Any?) -> Int? {
        if let value = value as? Int { return value }
        if let value = value as? NSNumber { return value.intValue }
        if let value = value as? String { return Int(value) }
        return nil
    }
    private static func int64(_ value: Any?) -> Int64? {
        if let value = value as? Int64 { return value }
        if let value = value as? Int { return Int64(value) }
        if let value = value as? NSNumber { return value.int64Value }
        if let value = value as? String { return Int64(value) }
        return nil
    }
    private static func double(_ value: Any?) -> Double? {
        if let value = value as? Double { return value }
        if let value = value as? NSNumber { return value.doubleValue }
        if let value = value as? String { return Double(value) }
        return nil
    }
    private static func dateFromEpoch(_ value: Any?) -> Date? {
        guard let seconds = int(value), seconds > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(seconds))
    }
}

@MainActor
final class TransmissionEngine: TorrentEngine {
    private let rpc = TransmissionRPCClient()
    private let daemon = TransmissionDaemonManager()
    private var continuation: AsyncStream<[TorrentStatus]>.Continuation?
    private var pollTask: Task<Void, Never>?

    func start() async throws {
        try await daemon.start()
        try await rpc.waitUntilReady()
        pollTask?.cancel()
        pollTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    func shutdown() async {
        pollTask?.cancel()
        pollTask = nil
        continuation?.finish()
        await daemon.stop()
    }

    func addTorrentFile(url: URL, savePath: URL) async throws -> TorrentID {
        guard url.pathExtension.lowercased() == "torrent" else { throw TorrentEngineError.invalidTorrentFile }
        let data = try Data(contentsOf: url)
        let id = try await rpc.addTorrent(arguments: ["metainfo": data.base64EncodedString(), "download-dir": savePath.path])
        await refresh()
        return TransmissionMapper.deterministicID(id)
    }

    func addMagnetLink(_ magnet: String, savePath: URL) async throws -> TorrentID {
        guard MagnetLinkValidator.isValid(magnet) else { throw TorrentEngineError.invalidMagnetLink }
        let id = try await rpc.addTorrent(arguments: ["filename": magnet, "download-dir": savePath.path])
        await refresh()
        return TransmissionMapper.deterministicID(id)
    }

    func addTorrentURL(_ url: URL, savePath: URL) async throws -> TorrentID {
        guard ["http", "https"].contains(url.scheme?.lowercased()) else { throw TorrentEngineError.invalidTorrentURL }
        let id = try await rpc.addTorrent(arguments: ["filename": url.absoluteString, "download-dir": savePath.path])
        await refresh()
        return TransmissionMapper.deterministicID(id)
    }

    func pause(_ id: TorrentID) async throws { try await rpc.call(method: "torrent-stop", arguments: ["ids": [try transmissionID(id)]]) ; await refresh() }
    func resume(_ id: TorrentID) async throws { try await rpc.call(method: "torrent-start", arguments: ["ids": [try transmissionID(id)]]) ; await refresh() }

    func remove(_ id: TorrentID, deleteFiles: Bool) async throws {
        try await rpc.call(method: "torrent-remove", arguments: ["ids": [try transmissionID(id)], "delete-local-data": deleteFiles])
        await refresh()
    }

    func setFilePriority(torrentID: TorrentID, fileIndex: Int, priority: FilePriority) async throws {
        let tid = try transmissionID(torrentID)
        var arguments: [String: Any] = ["ids": [tid]]
        if priority == .dontDownload {
            arguments["files-unwanted"] = [fileIndex]
        } else {
            arguments["files-wanted"] = [fileIndex]
            switch priority {
            case .low: arguments["priority-low"] = [fileIndex]
            case .normal: arguments["priority-normal"] = [fileIndex]
            case .high: arguments["priority-high"] = [fileIndex]
            case .dontDownload: break
            }
        }
        try await rpc.call(method: "torrent-set", arguments: arguments)
        await refresh()
    }

    func setSequentialDownload(torrentID: TorrentID, enabled: Bool) async throws {
        // Transmission 4 accepts this RPC field. If an older daemon ignores it, the call is harmless.
        try await rpc.call(method: "torrent-set", arguments: ["ids": [try transmissionID(torrentID)], "sequentialDownload": enabled, "sequential-download": enabled])
        await refresh()
    }

    func getTorrentStatus(_ id: TorrentID) async throws -> TorrentStatus {
        let statuses = try await fetchTorrents(ids: [try transmissionID(id)])
        guard let first = statuses.first else { throw TorrentEngineError.torrentNotFound }
        return first
    }

    func observeTorrents() -> AsyncStream<[TorrentStatus]> {
        AsyncStream { continuation in
            self.continuation = continuation
        }
    }

    private func refresh() async {
        do { continuation?.yield(try await fetchTorrents(ids: nil)) }
        catch { NSLog("MacTorrent Transmission refresh failed: \(error.localizedDescription)") }
    }

    private func fetchTorrents(ids: [Int]?) async throws -> [TorrentStatus] {
        let fields = ["id", "name", "percentDone", "status", "rateDownload", "rateUpload", "downloadedEver", "uploadedEver", "totalSize", "peersConnected", "eta", "hashString", "uploadRatio", "downloadDir", "addedDate", "doneDate", "metadataPercentComplete", "creator", "files", "fileStats", "peers", "trackerStats", "errorString", "desiredAvailable", "sequentialDownload"]
        var arguments: [String: Any] = ["fields": fields]
        if let ids { arguments["ids"] = ids }
        let result = try await rpc.call(method: "torrent-get", arguments: arguments)
        guard let args = result["arguments"] as? [String: Any], let raw = args["torrents"] as? [[String: Any]] else { return [] }
        return try raw.map { try TransmissionMapper.torrentStatus(from: $0) }
    }

    private func transmissionID(_ id: TorrentID) throws -> Int {
        guard let value = TransmissionMapper.transmissionID(from: id) else { throw TorrentEngineError.torrentNotFound }
        return value
    }
}

private extension TransmissionMapper {
    static func deterministicID(_ transmissionID: Int) -> TorrentID {
        TorrentID(uuidString: deterministicUUIDString(from: transmissionID)) ?? UUID()
    }
}

@MainActor
final class TransmissionRPCClient {
    private let endpoint = URL(string: "http://127.0.0.1:19091/transmission/rpc")!
    private var sessionID: String?

    func waitUntilReady() async throws {
        var lastError: Error?
        for _ in 0..<30 {
            do { _ = try await call(method: "session-get", arguments: [:]); return }
            catch { lastError = error; try await Task.sleep(for: .milliseconds(500)) }
        }
        throw lastError ?? TransmissionEngineError.daemonNotReady
    }

    @discardableResult
    func call(method: String, arguments: [String: Any]) async throws -> [String: Any] {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let sessionID { request.setValue(sessionID, forHTTPHeaderField: "X-Transmission-Session-Id") }
        request.httpBody = try JSONSerialization.data(withJSONObject: ["method": method, "arguments": arguments])
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode == 409, let newID = http.value(forHTTPHeaderField: "X-Transmission-Session-Id") {
            sessionID = newID
            return try await call(method: method, arguments: arguments)
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw TransmissionEngineError.rpcFailed("HTTP RPC failed") }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw TransmissionEngineError.rpcFailed("Invalid RPC JSON") }
        if let result = json["result"] as? String, result != "success" { throw TransmissionEngineError.rpcFailed(result) }
        return json
    }

    func addTorrent(arguments: [String: Any]) async throws -> Int {
        let response = try await call(method: "torrent-add", arguments: arguments)
        guard let args = response["arguments"] as? [String: Any] else { throw TransmissionEngineError.rpcFailed("Missing add response") }
        let added = (args["torrent-added"] ?? args["torrent-duplicate"]) as? [String: Any]
        guard let id = added?["id"] as? Int ?? (added?["id"] as? NSNumber)?.intValue else { throw TransmissionEngineError.rpcFailed("Missing torrent id") }
        return id
    }
}

@MainActor
final class TransmissionDaemonManager {
    private var process: Process?

    func start() async throws {
        if try await isRunning() { return }
        let daemonURL = try findDaemon()
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!.appendingPathComponent("MacTorrent/Transmission", isDirectory: true)
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory())
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        let p = Process()
        p.executableURL = daemonURL
        p.arguments = [
            "--foreground",
            "--config-dir", support.path,
            "--port", "19091",
            "--no-auth",
            "--download-dir", downloads.path,
            "--log-level", "error"
        ]
        p.standardOutput = Pipe()
        p.standardError = Pipe()
        try p.run()
        process = p
    }

    func stop() async {
        process?.terminate()
        process = nil
    }

    private func isRunning() async throws -> Bool {
        let url = URL(string: "http://127.0.0.1:19091/transmission/rpc")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 0.4
        request.httpBody = try JSONSerialization.data(withJSONObject: ["method": "session-get"])
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse { return [200, 409].contains(http.statusCode) }
        } catch { return false }
        return false
    }

    private func findDaemon() throws -> URL {
        let candidates = [
            Bundle.main.url(forResource: "transmission-daemon", withExtension: nil),
            URL(fileURLWithPath: "/opt/homebrew/bin/transmission-daemon"),
            URL(fileURLWithPath: "/usr/local/bin/transmission-daemon")
        ].compactMap { $0 }
        if let found = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0.path) }) { return found }
        throw TransmissionEngineError.daemonMissing
    }
}

enum TransmissionEngineError: LocalizedError {
    case daemonMissing
    case daemonNotReady
    case rpcFailed(String)

    var errorDescription: String? {
        switch self {
        case .daemonMissing: return "transmission-daemon is not installed. Install it with: brew install transmission-cli"
        case .daemonNotReady: return "Transmission daemon did not become ready in time"
        case .rpcFailed(let message): return "Transmission RPC failed: \(message)"
        }
    }
}
