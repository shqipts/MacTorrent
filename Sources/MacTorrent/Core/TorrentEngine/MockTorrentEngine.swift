import Foundation

@MainActor
final class MockTorrentEngine: TorrentEngine {
    private var torrents: [TorrentStatus] = []
    private var continuation: AsyncStream<[TorrentStatus]>.Continuation?
    private var progressTask: Task<Void, Never>?

    func start() async throws {
        emit()
        progressTask?.cancel()
        progressTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                self?.tick()
            }
        }
    }

    func shutdown() async {
        progressTask?.cancel()
        progressTask = nil
        continuation?.finish()
    }

    func addTorrentFile(url: URL, savePath: URL) async throws -> TorrentID {
        guard url.pathExtension.lowercased() == "torrent" else { throw TorrentEngineError.invalidTorrentFile }
        try validateSavePath(savePath)
        var torrent = TorrentStatus.legalDemo(name: url.deletingPathExtension().lastPathComponent)
        torrent.savePath = savePath
        torrents.insert(torrent, at: 0)
        emit()
        return torrent.id
    }

    func addMagnetLink(_ magnet: String, savePath: URL) async throws -> TorrentID {
        guard MagnetLinkValidator.isValid(magnet) else { throw TorrentEngineError.invalidMagnetLink }
        try validateSavePath(savePath)
        var torrent = TorrentStatus.legalDemo(name: displayName(fromMagnet: magnet) ?? "Magnet download")
        torrent.status = .downloadingMetadata
        torrent.savePath = savePath
        torrent.logs.append(TorrentLogEntry(date: Date(), level: "Info", message: "Magnet metadata requested"))
        torrents.insert(torrent, at: 0)
        emit()
        return torrent.id
    }

    func addTorrentURL(_ url: URL, savePath: URL) async throws -> TorrentID {
        guard ["http", "https"].contains(url.scheme?.lowercased()) else { throw TorrentEngineError.invalidTorrentURL }
        try validateSavePath(savePath)
        var torrent = TorrentStatus.legalDemo(name: url.lastPathComponent.isEmpty ? "Remote .torrent" : url.lastPathComponent)
        torrent.savePath = savePath
        torrent.logs.append(TorrentLogEntry(date: Date(), level: "Info", message: "Remote torrent URL queued"))
        torrents.insert(torrent, at: 0)
        emit()
        return torrent.id
    }

    func pause(_ id: TorrentID) async throws { try mutate(id) { $0.status = .paused; $0.downloadSpeed = 0 } }
    func resume(_ id: TorrentID) async throws { try mutate(id) { if $0.progress >= 1 { $0.status = .seeding } else { $0.status = .downloading } } }

    func remove(_ id: TorrentID, deleteFiles: Bool) async throws {
        guard let index = torrents.firstIndex(where: { $0.id == id }) else { throw TorrentEngineError.torrentNotFound }
        torrents.remove(at: index)
        emit()
    }

    func setFilePriority(torrentID: TorrentID, fileIndex: Int, priority: FilePriority) async throws {
        try mutate(torrentID) { torrent in
            guard torrent.files.indices.contains(fileIndex) else { return }
            torrent.files[fileIndex].priority = priority
        }
    }

    func setSequentialDownload(torrentID: TorrentID, enabled: Bool) async throws {
        try mutate(torrentID) { $0.sequentialDownload = enabled }
    }

    func getTorrentStatus(_ id: TorrentID) async throws -> TorrentStatus {
        guard let torrent = torrents.first(where: { $0.id == id }) else { throw TorrentEngineError.torrentNotFound }
        return torrent
    }

    func observeTorrents() -> AsyncStream<[TorrentStatus]> {
        AsyncStream { continuation in
            self.continuation = continuation
            continuation.yield(torrents)
        }
    }

    private func validateSavePath(_ url: URL) throws {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw TorrentEngineError.downloadFolderNotAccessible
        }
    }

    private func mutate(_ id: TorrentID, _ update: (inout TorrentStatus) -> Void) throws {
        guard let index = torrents.firstIndex(where: { $0.id == id }) else { throw TorrentEngineError.torrentNotFound }
        update(&torrents[index])
        emit()
    }

    private func emit() { continuation?.yield(torrents) }

    private func tick() {
        var changed = false
        for index in torrents.indices {
            guard torrents[index].status == .downloading || torrents[index].status == .downloadingMetadata else { continue }
            if torrents[index].status == .downloadingMetadata { torrents[index].status = .downloading }
            let step = Double.random(in: 0.01...0.035)
            torrents[index].progress = min(1, torrents[index].progress + step)
            torrents[index].downloadedSize = Int64(Double(torrents[index].totalSize) * torrents[index].progress)
            torrents[index].downloadSpeed = torrents[index].progress < 1 ? Int64.random(in: 500_000...3_500_000) : 0
            torrents[index].uploadSpeed = Int64.random(in: 30_000...250_000)
            torrents[index].eta = torrents[index].progress < 1 ? Double.random(in: 90...3_600) : nil
            for fileIndex in torrents[index].files.indices {
                torrents[index].files[fileIndex].progress = min(1, torrents[index].progress + Double(fileIndex) * 0.04)
            }
            if torrents[index].progress >= 1 {
                torrents[index].status = .completed
                torrents[index].completedDate = Date()
                torrents[index].logs.append(TorrentLogEntry(date: Date(), level: "Info", message: "Torrent completed"))
            }
            changed = true
        }
        if changed { emit() }
    }

    private func displayName(fromMagnet magnet: String) -> String? {
        URLComponents(string: magnet)?.queryItems?.first(where: { $0.name == "dn" })?.value?.replacingOccurrences(of: "+", with: " ")
    }
}
