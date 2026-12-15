import Foundation

public struct BridgeInstallCatalog: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let shortcutName: String
    public let iCloudURL: String?
    public var validatedURL: URL? {
        guard schemaVersion == 1, shortcutName == "StrawFocus Bridge", let iCloudURL else { return nil }
        return BridgeInstallation.shareURL(iCloudURL)
    }
}
public enum BridgeInstallation {
    public static let catalogURL = URL(string: "https://raw.githubusercontent.com/xuczxc100/StrawFocus/sidestore/bridge-install.json")!
    public static func shareURL(_ input: String) -> URL? {
        guard let c = URLComponents(string: input.trimmingCharacters(in: .whitespacesAndNewlines)),
              c.scheme == "https", let host = c.host?.lowercased(),
              ["www.icloud.com", "icloud.com"].contains(host),
              c.port == nil, c.user == nil, c.password == nil, c.query == nil, c.fragment == nil else { return nil }
        let p = c.path.split(separator: "/")
        guard p.count == 2, p[0] == "shortcuts", p[1].utf8.count == 32,
              p[1].utf8.allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }) else { return nil }
        return c.url
    }
    public static func verificationToken(_ input: String) -> String? {
        guard input.hasPrefix("verify:"), let uuid = UUID(uuidString: String(input.dropFirst(7))) else { return nil }
        return uuid.uuidString.lowercased()
    }
    public static func launchURL(name: String, input: String) -> URL? {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        var c = URLComponents(string: "shortcuts://run-shortcut")
        c?.queryItems = [URLQueryItem(name: "name", value: name), URLQueryItem(name: "input", value: "text"), URLQueryItem(name: "text", value: input)]
        return c?.url
    }
}
