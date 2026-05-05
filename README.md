# MacTorrent

MacTorrent is a native macOS BitTorrent client scaffold inspired by the feature set of XITRIX/iTorrent, redesigned for macOS with SwiftUI and privacy-first defaults.

This repository currently contains a working macOS SwiftUI app shell with a mock torrent engine. The UI is deliberately isolated from the engine through `TorrentEngine`, so the mock can be replaced by a libtorrent-rasterbar Objective-C++ bridge in the next phase.

## Current status

Implemented:

- SwiftUI macOS app targeting macOS 13+
- Sidebar: Torrents / RSS / Settings
- Torrent list with progress, speed, ETA, status, ratio-related detail data
- Detail inspector tabs: Overview, Files, Peers, Trackers, Pieces, Logs
- Add `.torrent` files from Finder/open panel/drag and drop
- Add magnet links and HTTP/HTTPS `.torrent` URLs through the add sheet
- Mock engine with live progress updates, pause/resume/remove, file priorities, sequential mode
- Menu bar status item with open/pause/resume/quit controls
- First-run legal-use notice
- Settings sections requested by the spec
- Safe defaults: RSS auto-download disabled, local server disabled, localhost bind, no analytics, no crash reports
- XCTest coverage for magnet validation and security/privacy defaults

Not implemented yet:

- Real libtorrent-rasterbar bridge
- SQLite persistence of torrents/RSS rules
- Real RSS fetch/parser and rule execution
- Real local HTTP/WebDAV server
- Real completion/error/disk-space notifications
- DMG packaging

## Legal-use notice

MacTorrent is a BitTorrent client for downloading and sharing legal content only. You are responsible for ensuring that the files you download and share are legal in your country.

The app must not include pirate indexes, copyrighted content, tracker-bypass features, DRM bypass, credential stealing, malware behavior, hidden mining, or features meant to hide illegal downloading.

## Build quick start

```bash
swift test
swift build
./build_app.sh
open MacTorrent.app
```

See [BUILD.md](BUILD.md) for dependencies and the libtorrent integration plan.

## Project structure

```text
Sources/MacTorrent/
├── App/MacTorrentApp.swift
├── Core/
│   ├── TorrentEngine/
│   │   ├── TorrentEngine.swift
│   │   ├── MockTorrentEngine.swift
│   │   └── TorrentModels.swift
│   └── Persistence/SettingsStore.swift
Tests/MacTorrentTests/
```

## Privacy

See [PRIVACY.md](PRIVACY.md). MacTorrent has no analytics or telemetry by default.
