import XCTest
@testable import MacTorrent

final class MagnetLinkTests: XCTestCase {
    func testValidBtihMagnetLinkIsAccepted() {
        let magnet = "magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567&dn=Legal+Test"
        XCTAssertTrue(MagnetLinkValidator.isValid(magnet))
    }

    func testNonMagnetURLIsRejected() {
        XCTAssertFalse(MagnetLinkValidator.isValid("https://example.com/file.torrent"))
    }

    func testMagnetWithoutBtihIsRejected() {
        XCTAssertFalse(MagnetLinkValidator.isValid("magnet:?dn=MissingHash"))
    }
}
