import Foundation

enum ServerBindMode: String, CaseIterable, Codable, Identifiable {
    case localhost = "localhost"
    case lan = "LAN"
    var id: String { rawValue }
}

enum EncryptionMode: String, CaseIterable, Codable, Identifiable {
    case enabled = "Enabled"
    case forced = "Forced"
    case disabled = "Disabled"
    var id: String { rawValue }
}

struct AppSettings: Codable, Equatable {
    var launchAtLogin: Bool
    var keepRunningInMenuBar: Bool
    var confirmBeforeRemovingTorrent: Bool
    var confirmBeforeDeletingFiles: Bool
    var defaultDownloadFolder: URL
    var askWhereToSaveEachTorrent: Bool
    var createSubfolderPerTorrent: Bool
    var moveCompletedDownloads: Bool
    var completedDownloadsFolder: URL?
    var listeningPort: Int
    var randomizePortOnLaunch: Bool
    var upnpEnabled: Bool
    var dhtEnabled: Bool
    var peerExchangeEnabled: Bool
    var localPeerDiscoveryEnabled: Bool
    var encryptionMode: EncryptionMode
    var globalDownloadLimitKBps: Int?
    var globalUploadLimitKBps: Int?
    var maxActiveDownloads: Int
    var maxActiveSeeds: Int
    var maxActiveTorrents: Int
    var stopSeedingRatio: Double?
    var stopSeedingAfterHours: Int?
    var feedRefreshIntervalMinutes: Int
    var autoDownloadRSSEnabled: Bool
    var notificationsEnabled: Bool
    var localServerEnabled: Bool
    var localServerPort: Int
    var serverBindMode: ServerBindMode
    var webServerUsername: String
    var webServerPassword: String
    var analyticsEnabled: Bool
    var crashReportsEnabled: Bool
    var cacheSizeMB: Int
    var connectionLimit: Int

    static let `default` = AppSettings(
        launchAtLogin: false,
        keepRunningInMenuBar: true,
        confirmBeforeRemovingTorrent: true,
        confirmBeforeDeletingFiles: true,
        defaultDownloadFolder: FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory()),
        askWhereToSaveEachTorrent: false,
        createSubfolderPerTorrent: true,
        moveCompletedDownloads: false,
        completedDownloadsFolder: nil,
        listeningPort: 6881,
        randomizePortOnLaunch: false,
        upnpEnabled: true,
        dhtEnabled: true,
        peerExchangeEnabled: true,
        localPeerDiscoveryEnabled: true,
        encryptionMode: .enabled,
        globalDownloadLimitKBps: nil,
        globalUploadLimitKBps: nil,
        maxActiveDownloads: 3,
        maxActiveSeeds: 5,
        maxActiveTorrents: 8,
        stopSeedingRatio: 2.0,
        stopSeedingAfterHours: 24,
        feedRefreshIntervalMinutes: 30,
        autoDownloadRSSEnabled: false,
        notificationsEnabled: true,
        localServerEnabled: false,
        localServerPort: 8080,
        serverBindMode: .localhost,
        webServerUsername: "",
        webServerPassword: "",
        analyticsEnabled: false,
        crashReportsEnabled: false,
        cacheSizeMB: 256,
        connectionLimit: 200
    )

    var isWebServerConfigurationSafe: Bool {
        guard localServerEnabled else { return true }
        switch serverBindMode {
        case .localhost: return true
        case .lan: return !webServerPassword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}

@MainActor
final class SettingsStore: ObservableObject {
    @Published var settings: AppSettings
    private let url: URL

    init(url: URL? = nil) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory())
        let folder = base.appendingPathComponent("MacTorrent", isDirectory: true)
        self.url = url ?? folder.appendingPathComponent("settings.json")
        if let data = try? Data(contentsOf: self.url), let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = decoded
        } else {
            settings = .default
        }
    }

    func save() {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(settings)
            try data.write(to: url, options: .atomic)
        } catch {
            NSLog("MacTorrent settings save failed: \(error.localizedDescription)")
        }
    }

    func reset() {
        settings = .default
        save()
    }
}
