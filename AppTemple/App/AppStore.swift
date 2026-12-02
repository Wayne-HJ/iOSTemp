import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class AppStore {
    enum DashboardDestination: Hashable { case addresses }

    let configuration: AppConfiguration
    let purchases: PurchaseStore
    private let repository: any AppRepository
    private var revision: Int?
    private var pendingWidgetRoute: OverviewWidgetRoute?
    private var active = true
    private(set) var data: AppData?
    private(set) var loadingError: AppError?
    var tab: AppTab.ID
    var dashboardPath: [DashboardDestination] = []
    var selectedMessageID: UUID?
    var messageColumn: NavigationSplitViewColumn = .sidebar

    init(configuration: AppConfiguration, repository: any AppRepository) {
        self.configuration = configuration
        purchases = PurchaseStore(catalog: configuration.purchaseCatalog)
        self.repository = repository
        tab = configuration.tabs.first?.id ?? .dashboard
    }

    func invalidate() {
        active = false
        data = nil
        pendingWidgetRoute = nil
    }

    var demoPasswordHint: String? { repository.demoPasswordHint }

    func load() async {
        guard data == nil else { return }
        loadingError = nil
        do {
            try await refresh()
        } catch is CancellationError {
        } catch {
            loadingError = error as? AppError ?? .storage
        }
    }

    func refresh() async throws {
        accept(try await repository.load())
    }

    func perform(_ action: AppAction) async throws {
        accept(try await repository.perform(action))
    }

    func observeUpdates() async {
        for await snapshot in repository.updates() { accept(snapshot) }
    }

    func requestVerification(_ channel: ContactChannel, value: String) async throws -> String? {
        try await repository.requestVerification(channel, value: value)
    }

    func mediaURL(for attachment: Attachment) async throws -> URL {
        try await repository.mediaURL(for: attachment)
    }

    func thread(_ id: UUID) -> MessageThread? {
        data?.threads.first { $0.id == id }
    }

    func openMessages(thread kind: ThreadKind? = nil) {
        guard configuration.hasTab(.messages) else {
            openDashboardOrFirstTab()
            return
        }
        let threadID = kind.flatMap { kind in data?.threads.first { $0.kind == kind }?.id }
        selectedMessageID = threadID
        messageColumn = threadID == nil ? .sidebar : .detail
        tab = .messages
    }

    func openWidget(_ route: OverviewWidgetRoute) {
        guard data != nil else {
            pendingWidgetRoute = route
            return
        }
        switch route {
        case .dashboard:
            openDashboardOrFirstTab()
        case .messages:
            openMessages()
        case .rewards:
            openMessages(thread: .system)
        }
    }

    private func openDashboardOrFirstTab() {
        dashboardPath = []
        tab = configuration.hasTab(.dashboard) ? .dashboard : (configuration.tabs.first?.id ?? .dashboard)
        if tab == .messages {
            selectedMessageID = nil
            messageColumn = .sidebar
        }
    }

    private func accept(_ snapshot: AppSnapshot) {
        guard active else { return }
        if let revision, snapshot.revision <= revision { return }
        revision = snapshot.revision
        data = snapshot.data
        loadingError = nil
        OverviewWidgetPublisher.publish(snapshot.data, includesMessages: configuration.hasTab(.messages))
        if let pendingWidgetRoute {
            self.pendingWidgetRoute = nil
            openWidget(pendingWidgetRoute)
        }
    }
}
