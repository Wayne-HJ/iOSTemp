import Foundation

struct OverviewWidgetSnapshot: Codable, Equatable {
    let counts: [String: Int]
    let languageCode: String
}

struct OverviewWidgetStore {
    static let kind = "AppTempleOverview"

    let directory: URL

    static func appGroup() -> Self? {
        guard let identifier = Bundle.main.object(forInfoDictionaryKey: "AppTempleAppGroup") as? String,
              let directory = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) else {
            return nil
        }
        return Self(directory: directory)
    }

    func load() -> OverviewWidgetSnapshot? {
        guard let data = try? Data(contentsOf: snapshotURL) else { return nil }
        return try? JSONDecoder().decode(OverviewWidgetSnapshot.self, from: data)
    }

    /// Returns true when the widget's visible data changes.
    func save(_ snapshot: OverviewWidgetSnapshot) throws -> Bool {
        guard load() != snapshot else { return false }
        try JSONEncoder().encode(snapshot).write(to: snapshotURL, options: .atomic)
        return true
    }

    func clear() throws -> Bool {
        guard FileManager.default.fileExists(atPath: snapshotURL.path) else { return false }
        try FileManager.default.removeItem(at: snapshotURL)
        return true
    }

    private var snapshotURL: URL { directory.appending(component: "overview-widget.json") }
}
