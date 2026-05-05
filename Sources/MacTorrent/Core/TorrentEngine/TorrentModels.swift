import Foundation

typealias TorrentID = UUID

enum TorrentStatusKind: String, CaseIterable, Codable, Identifiable {
    case paused = "Paused"
    case checking = "Checking"
    case downloadingMetadata = "Downloading metadata"
    case downloading = "Downloading"
    case seeding = "Seeding"
    case completed = "Completed"
    case error = "Error"
    case queued = "Queued"

    var id: String { rawValue }
}

enum FilePriority: String, CaseIterable, Codable, Identifiable {
    case dontDownload = "Do not download"
    case low = "Low"
    case normal = "Normal"
    case high = "High"

    var id: String { rawValue }
}

struct TorrentFileEntry: Identifiable, Hashable, Codable {
    let id: Int
    var path: String
    var size: Int64
    var progress: Double
    var priority: FilePriority
    var isSelected: Bool { priority != .dontDownload }
}

struct TorrentPeer: Identifiable, Hashable, Codable {
    var id = UUID()
    var ipAddress: String
    var clientName: String
    var country: String
    var downloadSpeed: Int64
    var uploadSpeed: Int64
    var progress: Double
}

struct TorrentTracker: Identifiable, Hashable, Codable {
    var id = UUID()
    var url: String
    var status: String
    var lastAnnounce: Date?
    var nextAnnounce: Date?
    var seeders: Int?
    var leechers: Int?
}

struct TorrentLogEntry: Identifiable, Hashable, Codable {
    var id = UUID()
    var date: Date
    var level: String
    var message: String
}

struct TorrentStatus: Identifiable, Hashable, Codable {
    var id: TorrentID
    var name: String
    var savePath: URL
    var hash: String
    var createdBy: String
    var progress: Double
    var downloadSpeed: Int64
    var uploadSpeed: Int64
    var eta: TimeInterval?
    var status: TorrentStatusKind
    var ratio: Double
    var totalSize: Int64
    var downloadedSize: Int64
    var seeders: Int
    var peers: Int
    var availability: Double
    var addedDate: Date
    var completedDate: Date?
    var sequentialDownload: Bool
    var files: [TorrentFileEntry]
    var peerList: [TorrentPeer]
    var trackers: [TorrentTracker]
    var logs: [TorrentLogEntry]

    var progressPercent: String { String(format: "%.1f%%", progress * 100) }
    var ratioString: String { String(format: "%.2f", ratio) }
    var totalSizeString: String { ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file) }
    var downloadedSizeString: String { ByteCountFormatter.string(fromByteCount: downloadedSize, countStyle: .file) }
    var etaString: String {
        guard let eta, eta.isFinite, eta > 0 else { return "—" }
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: eta) ?? "—"
    }

    static func legalDemo(name: String = "Legal Linux ISO Demo") -> TorrentStatus {
        let total: Int64 = 2_200_000_000
        return TorrentStatus(
            id: UUID(),
            name: name,
            savePath: FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory()),
            hash: "0123456789abcdef0123456789abcdef01234567",
            createdBy: "MockTorrentEngine",
            progress: 0.08,
            downloadSpeed: 1_250_000,
            uploadSpeed: 120_000,
            eta: 1_800,
            status: .downloading,
            ratio: 0.12,
            totalSize: total,
            downloadedSize: Int64(Double(total) * 0.08),
            seeders: 42,
            peers: 11,
            availability: 3.7,
            addedDate: Date(),
            completedDate: nil,
            sequentialDownload: false,
            files: [
                TorrentFileEntry(id: 0, path: "legal-linux.iso", size: total, progress: 0.08, priority: .normal),
                TorrentFileEntry(id: 1, path: "SHA256SUMS", size: 4_096, progress: 1, priority: .high)
            ],
            peerList: [
                TorrentPeer(ipAddress: "203.0.113.10", clientName: "libtorrent", country: "—", downloadSpeed: 400_000, uploadSpeed: 12_000, progress: 0.64),
                TorrentPeer(ipAddress: "198.51.100.21", clientName: "qBittorrent", country: "—", downloadSpeed: 200_000, uploadSpeed: 18_000, progress: 0.21)
            ],
            trackers: [
                TorrentTracker(url: "udp://tracker.opentrackr.org:1337", status: "Working", lastAnnounce: Date(), nextAnnounce: Date().addingTimeInterval(900), seeders: 42, leechers: 7)
            ],
            logs: [TorrentLogEntry(date: Date(), level: "Info", message: "Mock legal torrent added")]
        )
    }
}

struct MagnetLinkValidator {
    static func isValid(_ value: String) -> Bool {
        guard let components = URLComponents(string: value), components.scheme?.lowercased() == "magnet" else { return false }
        let xtValues = components.queryItems?.filter { $0.name == "xt" }.compactMap(\.value) ?? []
        return xtValues.contains { xt in
            let lower = xt.lowercased()
            guard lower.hasPrefix("urn:btih:") else { return false }
            let hash = String(lower.dropFirst("urn:btih:".count))
            return hash.range(of: "^[a-z2-7]{32}$|^[a-f0-9]{40}$", options: .regularExpression) != nil
        }
    }
}
