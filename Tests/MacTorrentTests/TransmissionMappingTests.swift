import XCTest
@testable import MacTorrent

final class TransmissionMappingTests: XCTestCase {
    func testTransmissionTorrentDictionaryMapsToTorrentStatus() throws {
        let dict: [String: Any] = [
            "id": 7,
            "name": "Ubuntu Legal Test.iso",
            "percentDone": 0.5,
            "status": 4,
            "rateDownload": 1024,
            "rateUpload": 256,
            "downloadedEver": 2048,
            "uploadedEver": 512,
            "totalSize": 4096,
            "peersConnected": 3,
            "eta": 60,
            "hashString": "0123456789abcdef0123456789abcdef01234567",
            "uploadRatio": 0.25,
            "downloadDir": "/tmp",
            "addedDate": 1_700_000_000,
            "doneDate": 0,
            "creator": "transmission",
            "files": [["name": "Ubuntu Legal Test.iso", "length": 4096, "bytesCompleted": 2048]],
            "fileStats": [["priority": 0, "wanted": true]],
            "peers": [["address": "203.0.113.1", "clientName": "libtorrent", "rateToClient": 10, "rateToPeer": 5, "progress": 0.75]],
            "trackerStats": [["announce": "udp://tracker.example:80", "lastAnnounceResult": "Success", "lastAnnounceTime": 1_700_000_010, "nextAnnounceTime": 1_700_000_900, "seederCount": 5, "leecherCount": 2]]
        ]

        let status = try TransmissionMapper.torrentStatus(from: dict)

        XCTAssertEqual(status.name, "Ubuntu Legal Test.iso")
        XCTAssertEqual(status.status, .downloading)
        XCTAssertEqual(status.progress, 0.5)
        XCTAssertEqual(status.files.first?.priority, .normal)
        XCTAssertEqual(status.peerList.first?.ipAddress, "203.0.113.1")
        XCTAssertEqual(status.trackers.first?.seeders, 5)
    }
}
