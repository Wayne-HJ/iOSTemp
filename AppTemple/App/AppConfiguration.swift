import SwiftUI

@MainActor
struct AppConfiguration {
    // Select .offline for a local-only app, or .backend(baseURL:) for a signed-in app.
    static let current: Self = .demo

    let environment: AppEnvironment
    var tabs: [AppTab]
    var profileSections: [ProfileSection]
    var theme = AppTheme()
    var purchaseCatalog = PurchaseCatalog.disabled

    static var offline: Self {
        Self(
            environment: .offline,
            tabs: [.dashboard(), .discover(), .profile()],
            profileSections: [
                ProfileSection(id: "personal", items: [.details()]),
                ProfileSection(id: "preferences", title: "Preferences", items: [.language()])
            ]
        )
    }

    static var demo: Self {
        var project = connectedLayout(environment: .demo)
        project.purchaseCatalog = .demo
        project.profileSections.insert(ProfileSection(id: "purchases", items: [.purchases()]), at: 1)
        return project
    }

    static func backend(baseURL: URL) -> Self {
        var project = connectedLayout(environment: .backend(baseURL: baseURL))
        project.profileSections.append(ProfileSection(id: "session", items: [.signOut]))
        return project
    }

    func hasTab(_ id: AppTab.ID) -> Bool { tabs.contains { $0.id == id } }

    func hasProfileItem(_ id: ProfileItem.ID) -> Bool {
        profileSections.contains { $0.items.contains { $0.id == id } }
    }

    private static func connectedLayout(environment: AppEnvironment) -> Self {
        Self(
            environment: environment,
            tabs: [.dashboard(), .discover(), .messages(), .profile()],
            profileSections: [
                ProfileSection(id: "personal", items: [.details()]),
                ProfileSection(id: "account", title: "Account", items: [.phone(), .email(), .password(), .addresses()]),
                ProfileSection(id: "preferences", title: "Preferences", items: [.language()]),
                ProfileSection(id: "support", items: [.support()])
            ]
        )
    }
}

struct AppTab: Identifiable {
    enum ID: Hashable { case dashboard, discover, messages, profile, custom(String) }

    enum Destination {
        case dashboard, discover, messages, profile
        case custom(String, @MainActor () -> AnyView)
    }

    let destination: Destination
    let title: LocalizedStringKey
    let icon: String

    var id: ID {
        switch destination {
        case .dashboard: .dashboard
        case .discover: .discover
        case .messages: .messages
        case .profile: .profile
        case let .custom(id, _): .custom(id)
        }
    }

    static func dashboard(title: LocalizedStringKey = "Home", icon: String = "rectangle.3.group") -> Self {
        Self(destination: .dashboard, title: title, icon: icon)
    }

    static func discover(title: LocalizedStringKey = "Discover", icon: String = "square.grid.2x2") -> Self {
        Self(destination: .discover, title: title, icon: icon)
    }

    static func messages(title: LocalizedStringKey = "Messages", icon: String = "bubble.left.and.bubble.right") -> Self {
        Self(destination: .messages, title: title, icon: icon)
    }

    static func profile(title: LocalizedStringKey = "Profile", icon: String = "person.crop.circle") -> Self {
        Self(destination: .profile, title: title, icon: icon)
    }

    static func page<Content: View>(
        id: String, title: LocalizedStringKey, icon: String,
        @ViewBuilder content: @escaping @MainActor () -> Content
    ) -> Self {
        Self(destination: .custom(id, { AnyView(content()) }), title: title, icon: icon)
    }
}

struct ProfileSection: Identifiable {
    let id: String
    var title: LocalizedStringKey? = nil
    var items: [ProfileItem]
}

enum ProfileItem: Identifiable {
    enum ID: Hashable { case details, phone, email, password, addresses, language, support, purchases, signOut, custom(String) }

    case details(
        title: LocalizedStringKey = "Edit personal details",
        icon: String = "person.crop.circle.fill",
        allowsAvatarEditing: Bool = true
    )
    case phone(title: LocalizedStringKey = "Phone", icon: String = "phone")
    case email(title: LocalizedStringKey = "Email", icon: String = "envelope")
    case password(title: LocalizedStringKey = "Change password", icon: String = "lock")
    case addresses(title: LocalizedStringKey = "Shipping addresses", icon: String = "shippingbox")
    case language(title: LocalizedStringKey = "Language", icon: String = "globe")
    case support(title: LocalizedStringKey = "Contact support", icon: String = "headphones")
    case purchases(title: LocalizedStringKey = "Purchases and subscriptions", icon: String = "cart")
    case signOut
    case custom(String, @MainActor () -> AnyView)

    var id: ID {
        switch self {
        case .details: .details
        case .phone: .phone
        case .email: .email
        case .password: .password
        case .addresses: .addresses
        case .language: .language
        case .support: .support
        case .purchases: .purchases
        case .signOut: .signOut
        case let .custom(id, _): .custom(id)
        }
    }

    static func row<Content: View>(id: String, @ViewBuilder content: @escaping @MainActor () -> Content) -> Self {
        .custom(id, { AnyView(content()) })
    }

    static func page<Content: View>(
        id: String, title: LocalizedStringKey, icon: String,
        @ViewBuilder content: @escaping @MainActor () -> Content
    ) -> Self {
        row(id: id) {
            NavigationLink(destination: content) {
                Label(title, systemImage: icon)
            }
        }
    }
}
