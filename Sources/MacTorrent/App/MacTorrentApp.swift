import AppKit
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

@main
struct MacTorrentApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var settingsStore = SettingsStore()
    @StateObject private var viewModel = TorrentViewModel(engine: TransmissionEngine())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settingsStore)
                .environmentObject(viewModel)
                .frame(minWidth: 1100, minHeight: 720)
                .onAppear { appDelegate.attach(viewModel: viewModel) }
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open Torrent File…") { viewModel.showOpenPanel() }.keyboardShortcut("o", modifiers: [.command])
                Button("Add Magnet or Link…") { viewModel.isShowingAddSheet = true }.keyboardShortcut("l", modifiers: [.command])
            }
            CommandMenu("Torrent") {
                Button("Pause Selected") { Task { await viewModel.pauseSelected() } }.keyboardShortcut(".", modifiers: [.command])
                Button("Resume Selected") { Task { await viewModel.resumeSelected() } }.keyboardShortcut("r", modifiers: [.command])
                Button("Remove Selected") { Task { await viewModel.removeSelected(deleteFiles: false) } }.keyboardShortcut(.delete, modifiers: [.command])
                Divider()
                Button("Pause All") { Task { await viewModel.pauseAll() } }
                Button("Resume All") { Task { await viewModel.resumeAll() } }
            }
        }

        Settings {
            SettingsView().environmentObject(settingsStore)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let menuBarController = MenuBarController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        NSApp.setActivationPolicy(.regular)
    }

    func attach(viewModel: TorrentViewModel) { menuBarController.attach(viewModel: viewModel) }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

@MainActor
final class MenuBarController {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private weak var viewModel: TorrentViewModel?

    func attach(viewModel: TorrentViewModel) {
        self.viewModel = viewModel
        updateTitle()
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open MacTorrent", action: #selector(openWindow), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Pause All", action: #selector(pauseAll), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Resume All", action: #selector(resumeAll), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    private func updateTitle() { statusItem.button?.title = "↓0 ↑0" }
    @objc private func openWindow() { NSApp.activate(ignoringOtherApps: true); NSApp.windows.first?.makeKeyAndOrderFront(nil) }
    @objc private func pauseAll() { Task { await viewModel?.pauseAll() } }
    @objc private func resumeAll() { Task { await viewModel?.resumeAll() } }
    @objc private func quit() { NSApp.terminate(nil) }
}

@MainActor
final class TorrentViewModel: ObservableObject {
    @Published var torrents: [TorrentStatus] = []
    @Published var selectedID: TorrentID?
    @Published var selectedSidebar: SidebarItem = .torrents
    @Published var isShowingAddSheet = false
    @Published var addInput = ""
    @Published var errorMessage: String?
    @Published var hasAcceptedLegalNotice = UserDefaults.standard.bool(forKey: "HasAcceptedLegalNotice")

    private let engine: TorrentEngine
    private var observeTask: Task<Void, Never>?
    private var defaultDownloadFolder: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory()) }

    init(engine: TorrentEngine) {
        self.engine = engine
        observeTask = Task { [weak self] in
            guard let self else { return }
            do { try await self.engine.start() } catch { self.errorMessage = error.localizedDescription }
            for await values in self.engine.observeTorrents() { self.torrents = values }
        }
    }

    var selectedTorrent: TorrentStatus? { torrents.first { $0.id == selectedID } }
    var totalDownloadSpeed: Int64 { torrents.reduce(0) { $0 + $1.downloadSpeed } }
    var totalUploadSpeed: Int64 { torrents.reduce(0) { $0 + $1.uploadSpeed } }

    func acceptLegalNotice() {
        hasAcceptedLegalNotice = true
        UserDefaults.standard.set(true, forKey: "HasAcceptedLegalNotice")
    }

    func showOpenPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "torrent") ?? .data]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK {
            for url in panel.urls { Task { await addTorrentFile(url) } }
        }
    }

    func addFromInput() async {
        let trimmed = addInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            if MagnetLinkValidator.isValid(trimmed) {
                selectedID = try await engine.addMagnetLink(trimmed, savePath: defaultDownloadFolder)
            } else if let url = URL(string: trimmed), ["http", "https"].contains(url.scheme?.lowercased()) {
                selectedID = try await engine.addTorrentURL(url, savePath: defaultDownloadFolder)
            } else {
                throw TorrentEngineError.invalidMagnetLink
            }
            addInput = ""
            isShowingAddSheet = false
        } catch { errorMessage = error.localizedDescription }
    }

    func addTorrentFile(_ url: URL) async {
        do { selectedID = try await engine.addTorrentFile(url: url, savePath: defaultDownloadFolder) }
        catch { errorMessage = error.localizedDescription }
    }

    func pauseSelected() async { guard let selectedID else { return }; try? await engine.pause(selectedID) }
    func resumeSelected() async { guard let selectedID else { return }; try? await engine.resume(selectedID) }
    func removeSelected(deleteFiles: Bool) async { guard let selectedID else { return }; try? await engine.remove(selectedID, deleteFiles: deleteFiles); self.selectedID = nil }
    func pauseAll() async { for torrent in torrents { try? await engine.pause(torrent.id) } }
    func resumeAll() async { for torrent in torrents { try? await engine.resume(torrent.id) } }
    func setSequential(_ enabled: Bool, for id: TorrentID) async { try? await engine.setSequentialDownload(torrentID: id, enabled: enabled) }
    func setPriority(torrentID: TorrentID, fileIndex: Int, priority: FilePriority) async { try? await engine.setFilePriority(torrentID: torrentID, fileIndex: fileIndex, priority: priority) }
    func reveal(_ torrent: TorrentStatus) { NSWorkspace.shared.activateFileViewerSelecting([torrent.savePath]) }
    func copyMagnet(_ torrent: TorrentStatus) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString("magnet:?xt=urn:btih:\(torrent.hash)&dn=\(torrent.name)", forType: .string) }
}

enum SidebarItem: String, CaseIterable, Identifiable { case torrents = "Torrents", rss = "RSS", settings = "Settings"; var id: String { rawValue } }

struct RootView: View {
    @EnvironmentObject private var viewModel: TorrentViewModel
    @EnvironmentObject private var settingsStore: SettingsStore

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $viewModel.selectedSidebar) { item in Label(item.rawValue, systemImage: icon(for: item)).tag(item) }
                .navigationSplitViewColumnWidth(min: 180, ideal: 220)
        } content: {
            switch viewModel.selectedSidebar {
            case .torrents: TorrentListView()
            case .rss: RSSView()
            case .settings: SettingsView()
            }
        } detail: {
            TorrentDetailView(torrent: viewModel.selectedTorrent)
        }
        .toolbar { ToolbarContentView() }
        .sheet(isPresented: $viewModel.isShowingAddSheet) { AddTorrentView() }
        .alert("MacTorrent Legal Use Notice", isPresented: Binding(get: { !viewModel.hasAcceptedLegalNotice }, set: { _ in })) {
            Button("I Understand") { viewModel.acceptLegalNotice() }
        } message: {
            Text("MacTorrent is a BitTorrent client for downloading and sharing legal content only. You are responsible for ensuring that the files you download and share are legal in your country.")
        }
        .alert("Error", isPresented: Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })) {
            Button("OK") { viewModel.errorMessage = nil }
        } message: { Text(viewModel.errorMessage ?? "Unknown error") }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            for provider in providers {
                provider.loadItem(forTypeIdentifier: "public.file-url") { data, _ in
                    guard let data = data as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    Task { await viewModel.addTorrentFile(url) }
                }
            }
            return true
        }
        .onOpenURL { url in
            Task {
                if url.scheme == "magnet" { viewModel.addInput = url.absoluteString; await viewModel.addFromInput() }
                else { await viewModel.addTorrentFile(url) }
            }
        }
    }

    private func icon(for item: SidebarItem) -> String {
        switch item { case .torrents: return "arrow.down.circle"; case .rss: return "dot.radiowaves.left.and.right"; case .settings: return "gearshape" }
    }
}

struct ToolbarContentView: ToolbarContent {
    @EnvironmentObject private var viewModel: TorrentViewModel
    var body: some ToolbarContent {
        ToolbarItemGroup {
            Button { viewModel.showOpenPanel() } label: { Label("Add Torrent", systemImage: "plus") }
            Button { viewModel.isShowingAddSheet = true } label: { Label("Add Magnet/Link", systemImage: "link.badge.plus") }
            Button { Task { await viewModel.pauseAll() } } label: { Label("Pause All", systemImage: "pause.fill") }
            Button { Task { await viewModel.resumeAll() } } label: { Label("Resume All", systemImage: "play.fill") }
            Spacer()
            Text("↓ \(formatSpeed(viewModel.totalDownloadSpeed))  ↑ \(formatSpeed(viewModel.totalUploadSpeed))").monospacedDigit()
        }
    }
}

struct TorrentListView: View {
    @EnvironmentObject private var viewModel: TorrentViewModel
    @State private var search = ""
    private var filtered: [TorrentStatus] { search.isEmpty ? viewModel.torrents : viewModel.torrents.filter { $0.name.localizedCaseInsensitiveContains(search) } }

    var body: some View {
        VStack {
            if filtered.isEmpty {
                VStack(spacing: 12) { Image(systemName: "arrow.down.circle").font(.system(size: 48)); Text("No Torrents").font(.title2); Text("Open a .torrent file, paste a magnet link, or drag a legal torrent here.").foregroundStyle(.secondary) }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(filtered, selection: $viewModel.selectedID) { torrent in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading) { Text(torrent.name).font(.headline); Text("\(torrent.status.rawValue) • \(torrent.downloadedSizeString) / \(torrent.totalSizeString) • ETA \(torrent.etaString)").font(.caption).foregroundStyle(.secondary) }
                        Spacer()
                        VStack(alignment: .trailing) { ProgressView(value: torrent.progress).frame(width: 150); Text("\(torrent.progressPercent)  ↓ \(formatSpeed(torrent.downloadSpeed))  ↑ \(formatSpeed(torrent.uploadSpeed))").font(.caption).monospacedDigit() }
                    }
                    .contextMenu { TorrentContextMenu(torrent: torrent) }
                    .tag(torrent.id)
                }
            }
        }
        .searchable(text: $search)
        .navigationTitle("Torrents")
    }
}

struct TorrentContextMenu: View {
    @EnvironmentObject private var viewModel: TorrentViewModel
    let torrent: TorrentStatus
    var body: some View {
        Button("Start / Resume") { Task { await viewModel.resumeSelected() } }
        Button("Pause") { Task { await viewModel.pauseSelected() } }
        Button("Stop") { Task { await viewModel.pauseSelected() } }
        Divider()
        Button("Reveal in Finder") { viewModel.reveal(torrent) }
        Button("Copy Magnet Link") { viewModel.copyMagnet(torrent) }
        Button("Force Recheck") { }
        Divider()
        Button("Remove Torrent Only", role: .destructive) { Task { await viewModel.removeSelected(deleteFiles: false) } }
        Button("Remove Torrent and Downloaded Files", role: .destructive) { Task { await viewModel.removeSelected(deleteFiles: true) } }
    }
}

struct TorrentDetailView: View {
    let torrent: TorrentStatus?
    var body: some View {
        if let torrent {
            TabView {
                OverviewTab(torrent: torrent).tabItem { Text("Overview") }
                FilesTab(torrent: torrent).tabItem { Text("Files") }
                PeersTab(torrent: torrent).tabItem { Text("Peers") }
                TrackersTab(torrent: torrent).tabItem { Text("Trackers") }
                PiecesTab(torrent: torrent).tabItem { Text("Pieces") }
                LogsTab(torrent: torrent).tabItem { Text("Logs") }
            }.padding().navigationTitle(torrent.name)
        } else {
            VStack(spacing: 12) { Image(systemName: "sidebar.right").font(.system(size: 44)); Text("Select a torrent to inspect details").foregroundStyle(.secondary) }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct OverviewTab: View { let torrent: TorrentStatus; var body: some View { Form { LabeledContent("Name", value: torrent.name); LabeledContent("Save path", value: torrent.savePath.path); LabeledContent("Size", value: torrent.totalSizeString); LabeledContent("Hash", value: torrent.hash); LabeledContent("Created by", value: torrent.createdBy); LabeledContent("Progress", value: torrent.progressPercent); LabeledContent("Download speed", value: formatSpeed(torrent.downloadSpeed)); LabeledContent("Upload speed", value: formatSpeed(torrent.uploadSpeed)); LabeledContent("ETA", value: torrent.etaString); LabeledContent("Ratio", value: torrent.ratioString); LabeledContent("Availability", value: String(format: "%.2f", torrent.availability)); LabeledContent("Added", value: torrent.addedDate.formatted()); if let completedDate = torrent.completedDate { LabeledContent("Completed", value: completedDate.formatted()) } } } }
struct FilesTab: View { @EnvironmentObject private var viewModel: TorrentViewModel; let torrent: TorrentStatus; var body: some View { VStack(alignment: .leading) { Toggle("Sequential Download", isOn: Binding(get: { torrent.sequentialDownload }, set: { enabled in Task { await viewModel.setSequential(enabled, for: torrent.id) } })); Text("Sequential mode downloads pieces in order when possible. It can reduce swarm efficiency and is off by default.").font(.caption).foregroundStyle(.secondary); List(torrent.files) { file in HStack { VStack(alignment: .leading) { Text(file.path); ProgressView(value: file.progress) }; Spacer(); Text(ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file)); Picker("Priority", selection: Binding(get: { file.priority }, set: { priority in Task { await viewModel.setPriority(torrentID: torrent.id, fileIndex: file.id, priority: priority) } })) { ForEach(FilePriority.allCases) { Text($0.rawValue).tag($0) } }.frame(width: 170) } } } } }
struct PeersTab: View { let torrent: TorrentStatus; var body: some View { List(torrent.peerList) { peer in HStack { Text(peer.ipAddress).frame(width: 140, alignment: .leading); Text(peer.clientName).frame(width: 120, alignment: .leading); Text(peer.country); Spacer(); Text("↓ \(formatSpeed(peer.downloadSpeed)) ↑ \(formatSpeed(peer.uploadSpeed))"); Text(String(format: "%.0f%%", peer.progress * 100)) } } } }
struct TrackersTab: View { let torrent: TorrentStatus; var body: some View { List(torrent.trackers) { tracker in VStack(alignment: .leading) { Text(tracker.url); Text("\(tracker.status) • seeders \(tracker.seeders ?? 0) • leechers \(tracker.leechers ?? 0)").font(.caption).foregroundStyle(.secondary) } } } }
struct PiecesTab: View { let torrent: TorrentStatus; var body: some View { VStack(alignment: .leading) { Text("Pieces").font(.headline); ProgressView(value: torrent.progress); Text("Mock piece map placeholder. The libtorrent bridge will provide exact piece availability in Phase 2.").foregroundStyle(.secondary) } } }
struct LogsTab: View { let torrent: TorrentStatus; var body: some View { List(torrent.logs) { log in Text("[\(log.level)] \(log.date.formatted()) — \(log.message)").monospaced() } } }

struct AddTorrentView: View {
    @EnvironmentObject private var viewModel: TorrentViewModel
    var body: some View { VStack(alignment: .leading, spacing: 12) { Text("Add Magnet Link or Torrent URL").font(.title2); TextField("magnet:?xt=urn:btih:… or https://example.com/file.torrent", text: $viewModel.addInput).textFieldStyle(.roundedBorder); HStack { Spacer(); Button("Cancel") { viewModel.isShowingAddSheet = false }; Button("Add") { Task { await viewModel.addFromInput() } }.keyboardShortcut(.defaultAction) } }.padding().frame(width: 560) }
}

struct RSSView: View { @State private var feedURL = ""; var body: some View { VStack(alignment: .leading, spacing: 12) { Text("RSS Manager").font(.largeTitle); HStack { TextField("RSS feed URL", text: $feedURL); Button("Add Feed") { } }; Text("Feeds and items will appear here. Auto-download rules are disabled by default and must be explicitly enabled per rule.").foregroundStyle(.secondary); List { Text("No RSS feeds configured") } }.padding().navigationTitle("RSS") } }

struct SettingsView: View {
    @EnvironmentObject private var store: SettingsStore
    var body: some View { TabView { GeneralSettings().tabItem { Text("General") }; DownloadsSettings().tabItem { Text("Downloads") }; NetworkSettings().tabItem { Text("Network") }; SpeedSettings().tabItem { Text("Speed Limits") }; QueueSettings().tabItem { Text("Queue") }; RSSSettings().tabItem { Text("RSS") }; NotificationSettings().tabItem { Text("Notifications") }; WebServerSettings().tabItem { Text("Web Server") }; PrivacySettings().tabItem { Text("Privacy") }; AdvancedSettings().tabItem { Text("Advanced") } }.padding().frame(minWidth: 760, minHeight: 520).onChange(of: store.settings) { _ in store.save() } }
}
struct GeneralSettings: View { @EnvironmentObject var store: SettingsStore; var body: some View { Form { Toggle("Launch at login", isOn: $store.settings.launchAtLogin); Toggle("Keep running in menu bar when window closed", isOn: $store.settings.keepRunningInMenuBar); Toggle("Confirm before removing torrent", isOn: $store.settings.confirmBeforeRemovingTorrent); Toggle("Confirm before deleting files", isOn: $store.settings.confirmBeforeDeletingFiles) } } }
struct DownloadsSettings: View { @EnvironmentObject var store: SettingsStore; var body: some View { Form { LabeledContent("Default download folder", value: store.settings.defaultDownloadFolder.path); Toggle("Ask where to save each torrent", isOn: $store.settings.askWhereToSaveEachTorrent); Toggle("Create subfolder per torrent", isOn: $store.settings.createSubfolderPerTorrent); Toggle("Move completed downloads", isOn: $store.settings.moveCompletedDownloads) } } }
struct NetworkSettings: View { @EnvironmentObject var store: SettingsStore; var body: some View { Form { Stepper("Listening port: \(store.settings.listeningPort)", value: $store.settings.listeningPort, in: 1...65535); Toggle("Randomize port on launch", isOn: $store.settings.randomizePortOnLaunch); Toggle("UPnP / NAT-PMP", isOn: $store.settings.upnpEnabled); Toggle("DHT", isOn: $store.settings.dhtEnabled); Toggle("Peer exchange", isOn: $store.settings.peerExchangeEnabled); Toggle("Local peer discovery", isOn: $store.settings.localPeerDiscoveryEnabled); Picker("Encryption", selection: $store.settings.encryptionMode) { ForEach(EncryptionMode.allCases) { Text($0.rawValue).tag($0) } } } } }
struct SpeedSettings: View { @EnvironmentObject var store: SettingsStore; var body: some View { Form { Text("Global download/upload limits support unlimited or custom KB/s. Numeric controls are wired in the engine bridge phase."); Toggle("Alternative speed limits schedule", isOn: .constant(false)) } } }
struct QueueSettings: View { @EnvironmentObject var store: SettingsStore; var body: some View { Form { Stepper("Max active downloads: \(store.settings.maxActiveDownloads)", value: $store.settings.maxActiveDownloads, in: 1...100); Stepper("Max active seeds: \(store.settings.maxActiveSeeds)", value: $store.settings.maxActiveSeeds, in: 1...100); Stepper("Max active torrents: \(store.settings.maxActiveTorrents)", value: $store.settings.maxActiveTorrents, in: 1...200) } } }
struct RSSSettings: View { @EnvironmentObject var store: SettingsStore; var body: some View { Form { Stepper("Feed refresh interval: \(store.settings.feedRefreshIntervalMinutes) minutes", value: $store.settings.feedRefreshIntervalMinutes, in: 5...1440); Toggle("Enable RSS auto-download globally", isOn: $store.settings.autoDownloadRSSEnabled); Text("Each rule must still be explicitly enabled.").foregroundStyle(.secondary) } } }
struct NotificationSettings: View { @EnvironmentObject var store: SettingsStore; var body: some View { Form { Toggle("Enable notifications", isOn: $store.settings.notificationsEnabled); Text("Torrent added, metadata downloaded, completed, error, and disk-space warning notifications are planned for the real engine phase.") } } }
struct WebServerSettings: View { @EnvironmentObject var store: SettingsStore; var body: some View { Form { Toggle("Enable local file server", isOn: $store.settings.localServerEnabled); Stepper("Port: \(store.settings.localServerPort)", value: $store.settings.localServerPort, in: 1024...65535); Picker("Bind mode", selection: $store.settings.serverBindMode) { ForEach(ServerBindMode.allCases) { Text($0.rawValue).tag($0) } }; TextField("Username", text: $store.settings.webServerUsername); SecureField("Password required for LAN access", text: $store.settings.webServerPassword); if !store.settings.isWebServerConfigurationSafe { Text("LAN access requires a non-empty password.").foregroundStyle(.red) }; Text("Server URL: http://127.0.0.1:\(store.settings.localServerPort)") } } }
struct PrivacySettings: View { @EnvironmentObject var store: SettingsStore; var body: some View { Form { Text("This app does not track your downloads, torrent names, magnet links, IP address, or usage behavior.").font(.headline); Toggle("Analytics", isOn: $store.settings.analyticsEnabled); Toggle("Crash reports", isOn: $store.settings.crashReportsEnabled); Text("Both analytics and crash reports are off by default. Do not enable telemetry without explicit opt-in.").foregroundStyle(.secondary) } } }
struct AdvancedSettings: View { @EnvironmentObject var store: SettingsStore; var body: some View { Form { Stepper("Cache size: \(store.settings.cacheSizeMB) MB", value: $store.settings.cacheSizeMB, in: 16...4096); Stepper("Connection limit: \(store.settings.connectionLimit)", value: $store.settings.connectionLimit, in: 20...5000); Button("Export Logs") { }; Button("Reset App Database", role: .destructive) { } } } }

func formatSpeed(_ bytes: Int64) -> String { bytes <= 0 ? "0 B/s" : ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) + "/s" }
