import Foundation

enum OverviewWidgetRoute: String {
    case dashboard, messages, rewards

    private static let host = "widget"

    private static var scheme: String? {
        Bundle.main.object(forInfoDictionaryKey: "AppTempleURLScheme") as? String
    }

    var url: URL? {
        guard let scheme = Self.scheme else { return nil }
        var components = URLComponents()
        components.scheme = scheme
        components.host = Self.host
        components.path = "/\(rawValue)"
        return components.url
    }

    init?(url: URL) {
        guard let scheme = Self.scheme,
              let urlScheme = url.scheme, urlScheme.caseInsensitiveCompare(scheme) == .orderedSame,
              url.host == Self.host, url.user == nil, url.password == nil, url.port == nil,
              url.query == nil, url.fragment == nil else { return nil }
        self.init(rawValue: String(url.path.dropFirst()))
    }
}
