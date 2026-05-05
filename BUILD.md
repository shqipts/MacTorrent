# Building MacTorrent

## Requirements

- macOS 13 Ventura or newer
- Xcode 15+ / Swift 6-compatible toolchain
- Swift Package Manager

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

## Create a local `.app` bundle

```bash
./build_app.sh
open MacTorrent.app
```

`build_app.sh` performs a release build, creates `MacTorrent.app`, writes a minimal Info.plist with the `magnet:` URL scheme, copies the Swift executable, and ad-hoc signs the bundle if `codesign` is available.

## Future libtorrent-rasterbar integration

The source currently uses `MockTorrentEngine`. The real engine should replace it behind the existing protocol:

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
