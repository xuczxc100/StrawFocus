import Foundation
import XCTest
@testable import FocusCore

final class BridgeInstallationTests: XCTestCase {
    let link = "https://www.icloud.com/shortcuts/0123456789abcdef0123456789abcdef"
    func testStrictShareURL() {
        XCTAssertNotNil(BridgeInstallation.shareURL(link))
        for bad in ["http://www.icloud.com/shortcuts/0123456789abcdef0123456789abcdef", "https://www.icloud.com.evil.com/shortcuts/0123456789abcdef0123456789abcdef", "https://www.icloud.com/shortcuts/no", link + "?x=1", "https://example.com/test.shortcut"] {
            XCTAssertNil(BridgeInstallation.shareURL(bad))
        }
    }
    func testTokenAndLaunch() {
        let token = UUID().uuidString.lowercased()
        XCTAssertEqual(BridgeInstallation.verificationToken("verify:" + token), token)
        XCTAssertNil(BridgeInstallation.verificationToken("verify:invalid"))
        XCTAssertNil(BridgeInstallation.verificationToken("native"))
        let url = BridgeInstallation.launchURL(name: "StrawFocus Bridge", input: "verify:" + token)!
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(items?.first(where: { $0.name == "text" })?.value, "verify:" + token)
        XCTAssertEqual(items?.first(where: { $0.name == "name" })?.value, "StrawFocus Bridge")
    }
    func testEmptyCatalogIsNotInstallable() throws {
        let json = Data("{\"schemaVersion\":1,\"shortcutName\":\"StrawFocus Bridge\",\"iCloudURL\":null}".utf8)
        XCTAssertNil(try JSONDecoder().decode(BridgeInstallCatalog.self, from: json).validatedURL)
    }
}
