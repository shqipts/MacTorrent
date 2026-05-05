import Foundation

@MainActor
protocol TorrentEngine: AnyObject {
    func start() async throws
    func shutdown() async
    func addTorrentFile(url: URL, savePath: URL) async throws -> TorrentID
    func addMagnetLink(_ magnet: String, savePath: URL) async throws -> TorrentID
    func addTorrentURL(_ url: URL, savePath: URL) async throws -> TorrentID
    func pause(_ id: TorrentID) async throws
    func resume(_ id: TorrentID) async throws
    func remove(_ id: TorrentID, deleteFiles: Bool) async throws
    func setFilePriority(torrentID: TorrentID, fileIndex: Int, priority: FilePriority) async throws
    func setSequentialDownload(torrentID: TorrentID, enabled: Bool) async throws
    func getTorrentStatus(_ id: TorrentID) async throws -> TorrentStatus
    func observeTorrents() -> AsyncStream<[TorrentStatus]>
}

enum TorrentEngineError: LocalizedError {
    case invalidTorrentFile
    case invalidMagnetLink
    case invalidTorrentURL
    case torrentNotFound
    case downloadFolderNotAccessible

    var errorDescription: String? {
        switch self {
        case .invalidTorrentFile: return "Invalid torrent file"
        case .invalidMagnetLink: return "Invalid magnet link"
        case .invalidTorrentURL: return "Invalid torrent URL"
        case .torrentNotFound: return "Torrent not found"
        case .downloadFolderNotAccessible: return "Download folder not accessible"
        }
    }
}
