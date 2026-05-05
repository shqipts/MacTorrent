# MacTorrent MVP Scaffold Implementation Plan

> **For Hermes:** Implement directly in one controlled pass; this is a greenfield scaffold with tests and docs.

**Goal:** Build a native macOS SwiftUI torrent-client scaffold that matches the supplied MacTorrent spec through Phase 1 and a mock Phase 2 engine.

**Architecture:** Use Swift Package Manager with a macOS executable target and a test target. UI talks to a `TorrentEngine` protocol only; `MockTorrentEngine` simulates torrents and is swappable for a future libtorrent Objective-C++ bridge. Keep legal/privacy defaults explicit in docs and first-run UI.

**Tech Stack:** Swift 6, SwiftUI, AppKit, UserNotifications, XCTest, Swift Package Manager.

---

## Task 1: Reset package metadata for macOS 13+
- Modify `Package.swift` to target macOS 13 and add `MacTorrentTests`.
- Verification: `swift package describe` succeeds.

## Task 2: Add tests first
- Create `Tests/MacTorrentTests/MagnetLinkTests.swift` for magnet validation.
- Create `Tests/MacTorrentTests/SettingsStoreTests.swift` for privacy/security defaults.
- Run `swift test` and verify tests fail because implementation is missing.

## Task 3: Implement model/settings/engine core
- Create `Core/TorrentEngine/TorrentModels.swift`.
- Create `Core/TorrentEngine/TorrentEngine.swift`.
- Create `Core/TorrentEngine/MockTorrentEngine.swift`.
- Create `Core/Persistence/SettingsStore.swift`.
- Verification: targeted tests pass.

## Task 4: Implement SwiftUI macOS shell
- Create app delegate, menu bar controller, root split view, torrent list/detail, add torrent sheet, RSS/settings/privacy/web server screens.
- Include legal first-run notice and disabled-by-default RSS auto-download and local server controls.
- Verification: `swift build` succeeds.

## Task 5: Add docs and app bundle helper
- Add `README.md`, `BUILD.md`, `PRIVACY.md`, `LICENSE`, and `build_app.sh`.
- Verification: `swift test`, `swift build`, `./build_app.sh` all succeed locally.
