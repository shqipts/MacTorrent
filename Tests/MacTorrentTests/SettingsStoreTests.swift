import XCTest
@testable import MacTorrent

final class SettingsStoreTests: XCTestCase {
    func testSecurityAndPrivacyDefaultsAreSafe() {
        let defaults = AppSettings.default
        XCTAssertFalse(defaults.autoDownloadRSSEnabled)
        XCTAssertFalse(defaults.localServerEnabled)
        XCTAssertEqual(defaults.serverBindMode, .localhost)
        XCTAssertFalse(defaults.analyticsEnabled)
        XCTAssertFalse(defaults.crashReportsEnabled)
    }

    func testLANServerRequiresPassword() {
        var settings = AppSettings.default
        settings.serverBindMode = .lan
        settings.localServerEnabled = true
        settings.webServerPassword = ""
        XCTAssertFalse(settings.isWebServerConfigurationSafe)

        settings.webServerPassword = "correct horse battery staple"
        XCTAssertTrue(settings.isWebServerConfigurationSafe)
    }
}
