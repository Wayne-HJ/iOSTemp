enum OverviewWidgetContent {
    struct Metric: Identifiable {
        let id: String
        let title: String
        let icon: String
        let route: OverviewWidgetRoute
        let previewValue: Int
    }

    static let title = "Overview"
    static let description = "See your app overview from the Home Screen."
    static let emptyMessage = "Open the app to sync your overview."
    static let icon = "rectangle.3.group"
    static let defaultRoute: OverviewWidgetRoute = .dashboard

    static let unread = Metric(id: "unread", title: "Unread", icon: "bubble.left", route: .messages, previewValue: 3)
    static let rewards = Metric(id: "rewards", title: "Rewards", icon: "gift", route: .rewards, previewValue: 1)
    static let records = Metric(id: "records", title: "Records", icon: "list.bullet.rectangle", route: .dashboard, previewValue: 4)

    static let smallMetrics = [unread, rewards]
    static let smallFallbackMetrics = [records]
    static let mediumMetrics = [unread, rewards, records]

    static var previewCounts: [String: Int] {
        (smallMetrics + smallFallbackMetrics + mediumMetrics).reduce(into: [:]) { counts, metric in
            counts[metric.id] = metric.previewValue
        }
    }
}
