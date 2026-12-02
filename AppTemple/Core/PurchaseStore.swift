import Observation
import StoreKit

@MainActor
@Observable
final class PurchaseStore {
    enum CatalogState {
        case idle, loading, loaded([String: Product]), failed
    }

    enum Operation: Equatable {
        case purchase(String), restore
    }

    enum PurchaseOutcome {
        case completed, pending, cancelled
    }

    enum PurchaseError: Error {
        case unavailable, unverified
    }

    let catalog: PurchaseCatalog
    let listedProducts: [PurchaseProduct]
    private let productsByID: [String: PurchaseProduct]

    private(set) var catalogState: CatalogState = .idle
    private(set) var operation: Operation?
    private(set) var activeProductIDs: Set<String> = []
    @ObservationIgnored private var refreshGeneration = 0
    @ObservationIgnored private var transactionUpdates: Task<Void, Never>?
    @ObservationIgnored private var subscriptionUpdates: Task<Void, Never>?

    init(catalog: PurchaseCatalog) {
        self.catalog = catalog
        let products = Dictionary(catalog.products.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        productsByID = products
        var seen: Set<String> = []
        listedProducts = catalog.products.filter { seen.insert($0.id).inserted && $0.isListed }
        guard !products.isEmpty else { return }

        transactionUpdates = Task { [weak self] in
            for await result in Transaction.updates {
                try? await self?.deliver(result)
            }
        }
        if products.values.contains(where: { $0.kind == .subscription }) {
            subscriptionUpdates = Task { [weak self] in
                for await _ in Product.SubscriptionInfo.Status.updates {
                    await self?.refreshEntitlements()
                }
            }
        }
    }

    deinit {
        transactionUpdates?.cancel()
        subscriptionUpdates?.cancel()
    }

    var canMakePayments: Bool { StoreKit.AppStore.canMakePayments }

    func hasEntitlement(_ entitlement: PurchaseEntitlement) -> Bool {
        activeProductIDs.contains { productsByID[$0]?.entitlement == entitlement }
    }

    func loadProducts() async {
        if case .loading = catalogState { return }
        guard !listedProducts.isEmpty else { return }
        let previous = catalogState
        catalogState = .loading
        do {
            let products = try await Product.products(for: listedProducts.map(\.id))
            try Task.checkCancellation()
            let validProducts = products.filter { productsByID[$0.id]?.kind.storeKitType == $0.type }
            catalogState = .loaded(Dictionary(uniqueKeysWithValues: validProducts.map { ($0.id, $0) }))
        } catch {
            catalogState = Task.isCancelled ? previous : .failed
        }
    }

    @discardableResult
    func refreshEntitlements() async -> Set<String> {
        guard !productsByID.isEmpty else { return [] }
        refreshGeneration += 1
        let generation = refreshGeneration
        var active: Set<String> = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               productsByID[transaction.productID]?.kind.storeKitType == transaction.productType,
               transaction.revocationDate == nil, !transaction.isUpgraded {
                active.insert(transaction.productID)
            }
        }
        if generation == refreshGeneration && !Task.isCancelled { activeProductIDs = active }
        return active
    }

    func purchase(_ id: String, using confirm: (Product) async throws -> Product.PurchaseResult) async throws -> PurchaseOutcome {
        guard operation == nil, !activeProductIDs.contains(id) else { return .cancelled }
        guard canMakePayments, case .loaded(let products) = catalogState, let product = products[id] else {
            throw PurchaseError.unavailable
        }
        operation = .purchase(id)
        defer { operation = nil }

        switch try await confirm(product) {
        case .success(let result):
            try await deliver(result, expectedID: id)
            return .completed
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            throw PurchaseError.unavailable
        }
    }

    func restore() async throws -> Bool? {
        guard operation == nil else { return nil }
        operation = .restore
        defer { operation = nil }
        try await StoreKit.AppStore.sync()
        return !(await refreshEntitlements()).isEmpty
    }

    private func deliver(_ result: VerificationResult<Transaction>, expectedID: String? = nil) async throws {
        guard case .verified(let transaction) = result,
              productsByID[transaction.productID]?.kind.storeKitType == transaction.productType,
              expectedID == nil || expectedID == transaction.productID else {
            throw PurchaseError.unverified
        }
        await refreshEntitlements()
        await transaction.finish()
    }
}

private extension PurchaseProduct.Kind {
    var storeKitType: Product.ProductType {
        switch self {
        case .subscription: .autoRenewable
        case .oneTime: .nonConsumable
        }
    }
}
