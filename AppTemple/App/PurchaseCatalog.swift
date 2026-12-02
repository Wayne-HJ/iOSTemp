import Foundation

struct PurchaseEntitlement: Hashable {
    let id: String

    static let premium = Self(id: "premium")
    static let permanentUnlock = Self(id: "permanent-unlock")
}

struct PurchaseProduct: Identifiable {
    enum Kind: CaseIterable {
        case subscription, oneTime
    }

    let id: String
    let kind: Kind
    let entitlement: PurchaseEntitlement
    var isListed = true
}

struct PurchaseCatalog {
    let products: [PurchaseProduct]
    var termsOfUseURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")
    var privacyPolicyURL: URL?

    static let disabled = Self(products: [])

    static let demo = Self(products: [
        .init(id: "com.apptemple.demo.premium.monthly", kind: .subscription, entitlement: .premium),
        .init(id: "com.apptemple.demo.premium.yearly", kind: .subscription, entitlement: .premium),
        .init(id: "com.apptemple.demo.permanent", kind: .oneTime, entitlement: .permanentUnlock)
    ])
}
