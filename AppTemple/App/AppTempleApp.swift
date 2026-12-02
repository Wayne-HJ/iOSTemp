import SwiftUI

@main
@MainActor
struct AppTempleApp: App {
    @State private var runtime = Runtime(configuration: AppConfiguration.current)

    private enum Runtime {
        case local(AppStore)
        case backend(AccountStore)

        @MainActor
        init(configuration: AppConfiguration) {
            switch configuration.environment {
            case .backend(let baseURL):
                self = .backend(AccountStore(configuration: configuration, baseURL: baseURL))
            case .offline:
                self = .local(AppStore(configuration: configuration, repository: LocalRepository(mode: .offline)))
            case .demo:
                self = .local(AppStore(configuration: configuration, repository: LocalRepository(mode: .demo)))
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            switch runtime {
            case .local(let store):
                appContent(store)
                    .onOpenURL { if let route = OverviewWidgetRoute(url: $0) { store.openWidget(route) } }
            case .backend(let account):
                Group {
                    if let store = account.app {
                        appContent(store).id(account.sessionID)
                    } else {
                        AccountView().appPageTheme(.signIn)
                            .environment(\.appTheme, account.configuration.theme)
                    }
                }
                .environment(account)
                .task { account.restore() }
                .onOpenURL { if let route = OverviewWidgetRoute(url: $0) { account.openWidget(route) } }
            }
        }
    }

    private func appContent(_ store: AppStore) -> some View {
        RootView()
            .environment(store)
            .environment(store.purchases)
            .environment(\.appTheme, store.configuration.theme)
            .environment(\.appPalette, store.configuration.theme.palette)
            .tint(store.configuration.theme.palette.accent)
            .environment(\.locale, Locale(identifier: store.data?.profile.language.rawValue ?? AppLanguage.deviceDefault.rawValue))
    }
}

private struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var store = store
        Group {
            if store.data != nil {
                if store.configuration.tabs.isEmpty {
                    page(.dashboard)
                } else {
                    TabView(selection: $store.tab) {
                        ForEach(store.configuration.tabs) { tab in
                            page(tab.destination)
                                .appTabBarAppearance(store.configuration.theme.tabBar)
                                .tabItem { Label(tab.title, systemImage: tab.icon) }
                                .badge(tab.id == .messages ? (store.data?.unreadCount ?? 0) : 0)
                                .tag(tab.id)
                        }
                    }
                }
            } else if let error = store.loadingError {
                ContentUnavailableView {
                    Label("Unable to load", systemImage: "exclamationmark.circle")
                } description: {
                    Text(error.label)
                } actions: {
                    Button("Retry") { Task { await store.load() } }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(store.configuration.theme.palette.background)
                .foregroundStyle(store.configuration.theme.palette.text)
            } else {
                ProgressView("Loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(store.configuration.theme.palette.background)
                    .foregroundStyle(store.configuration.theme.palette.text)
            }
        }
        .task { await store.load() }
        .task { await store.observeUpdates() }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { Task { await store.purchases.refreshEntitlements() } }
        }
    }

    @ViewBuilder
    private func page(_ destination: AppTab.Destination) -> some View {
        @Bindable var store = store
        switch destination {
        case .dashboard:
            NavigationStack(path: $store.dashboardPath) { DashboardView().appPageTheme(.dashboard) }
        case .discover:
            NavigationStack { DiscoverView().appPageTheme(.discover) }
        case .messages:
            MessagesPage()
        case .profile:
            NavigationStack { ProfileView().appPageTheme(.profile) }
        case let .custom(id, content):
            NavigationStack { content().appPageTheme(.custom(id)) }
        }
    }
}
