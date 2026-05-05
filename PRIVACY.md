# MacTorrent Privacy Policy

MacTorrent is designed with privacy-first defaults.

## Plain-language statement

This app does not track your downloads, torrent names, magnet links, IP address, or usage behavior.

## Defaults

- Analytics: off
- Telemetry: off
- Crash reports: off
- RSS auto-download: off
- Local file server: off
- LAN server access: opt-in only
- LAN server password: required when LAN access is enabled

## Local data

The app may store local settings such as download folder, speed limits, queue settings, RSS feed URLs, RSS rules, and torrent state. This data is stored locally on your Mac.

## Logs

Future engine logs should be written to `~/Library/Logs/MacTorrent/` and must not log full magnet links by default.

## Network behavior

MacTorrent connects to torrent peers, trackers, DHT, RSS feeds, and optional local sharing endpoints only as configured by the user. The local sharing server is disabled by default and binds to localhost by default.
