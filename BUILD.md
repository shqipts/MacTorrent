# Building MacTorrent

## Requirements

- macOS 13 Ventura or newer
- Xcode 15+ / Swift 6-compatible toolchain
- Swift Package Manager
- `transmission-daemon` for the current real backend

Verified in this environment with:

```bash
swift --version
swift test
swift build
```

## Build the Swift package

```bash
cd /Users/shqipts/MacTorrent
swift test
swift build
```

Install the torrent backend dependency if needed:

```bash
brew install transmission-cli
```

## Create a local `.app` bundle

```bash
./build_app.sh
open MacTorrent.app
```

`build_app.sh` performs a release build, creates `MacTorrent.app`, writes a minimal Info.plist with the `magnet:` URL scheme, copies the Swift executable, copies `transmission-daemon` into the app resources when available, and ad-hoc signs the bundle if `codesign` is available.

## Current backend

The current app launches a local `transmission-daemon` on `127.0.0.1:19091` with authentication disabled and communicates over Transmission RPC. It is local-only and controlled by the app.

## Future direct libtorrent-rasterbar integration

The source currently ships with `TransmissionEngine`. A future direct libtorrent engine should replace it behind the existing protocol:

```swift
@MainActor
protocol TorrentEngine {
    func addTorrentFile(url: URL, savePath: URL) async throws -> TorrentID
    func addMagnetLink(_ magnet: String, savePath: URL) async throws -> TorrentID
    func setFilePriority(torrentID: TorrentID, fileIndex: Int, priority: FilePriority) async throws
    func setSequentialDownload(torrentID: TorrentID, enabled: Bool) async throws
    func observeTorrents() -> AsyncStream<[TorrentStatus]>
}
```

Recommended dependency install:

```bash
brew install cmake boost openssl libtorrent-rasterbar
```

Recommended bridge layout:

```text
TorrentCoreCPP/
├── LibtorrentWrapper.hpp
├── LibtorrentWrapper.cpp
├── TorrentBridge.h
└── TorrentBridge.mm
```

Swift should talk only to `TorrentBridge`, not directly to C++ libtorrent types.

## Sandboxing notes

For a signed sandbox build, start with these entitlements:

```xml
com.apple.security.app-sandbox
com.apple.security.files.user-selected.read-write
com.apple.security.network.client
com.apple.security.network.server
```

Use security-scoped bookmarks for user-selected download folders. If libtorrent direct linking has sandbox issues, document the exact failing operation and provide a non-sandboxed development build.

## Legal test torrents only

Use Linux ISO torrents, open-source project torrents, or public-domain media torrents. Do not test with copyrighted content unless you have rights.
