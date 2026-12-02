import WidgetKit

enum OverviewWidgetPublisher {
    static func clear() {
        guard let store = OverviewWidgetStore.appGroup(), (try? store.clear()) == true else { return }
        WidgetCenter.shared.reloadTimelines(ofKind: OverviewWidgetStore.kind)
    }

    static func publish(_ data: AppData, includesMessages: Bool) {
        var counts = [OverviewWidgetContent.records.id: data.records.count]
        if includesMessages {
            counts[OverviewWidgetContent.unread.id] = data.unreadCount
            counts[OverviewWidgetContent.rewards.id] = data.pendingRewards
        }
        let snapshot = OverviewWidgetSnapshot(
            counts: counts,
            languageCode: data.profile.language.rawValue
        )
        guard let store = OverviewWidgetStore.appGroup(),
              (try? store.save(snapshot)) == true else { return }
        WidgetCenter.shared.reloadTimelines(ofKind: OverviewWidgetStore.kind)
    }
}
