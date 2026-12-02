import StoreKit
import SwiftUI

struct PurchasesView: View {
    @Environment(PurchaseStore.self) private var store
    @Environment(\.appPalette) private var palette
    @Environment(\.purchase) private var confirmPurchase
    @State private var notice: Notice?
    @State private var managingSubscriptions = false

    private enum Notice: String, Identifiable {
        case completed = "Purchase confirmed"
        case pending = "Purchase is pending approval. Access updates once it is confirmed."
        case failed = "The purchase could not be completed. Try again."
        case unverified = "The purchase could not be verified. Try restoring purchases."
        case restored = "Your purchases are up to date."
        case nothingToRestore = "No active purchases were found."
        case restoreFailed = "Purchases could not be restored. Try again."

        var id: Self { self }
    }

    var body: some View {
        List {
            if !store.canMakePayments {
                Label("Purchases are restricted on this device.", systemImage: "exclamationmark.circle")
                    .listRowBackground(palette.surface)
            }
            if !store.listedProducts.isEmpty { catalogSections }

            Section("Purchases") {
                Button {
                    Task { await restore() }
                } label: {
                    if store.operation == .restore {
                        ProgressView("Restoring purchases…")
                    } else {
                        Text("Restore purchases")
                    }
                }
                .disabled(store.operation != nil)
                .listRowBackground(palette.surface)

                if store.catalog.products.contains(where: { $0.kind == .subscription }) {
                    Button("Manage subscriptions") { managingSubscriptions = true }
                        .disabled(store.operation != nil)
                        .listRowBackground(palette.surface)
                }
            }

            if store.catalog.termsOfUseURL != nil || store.catalog.privacyPolicyURL != nil {
                Section {
                    if let terms = store.catalog.termsOfUseURL {
                        Link("Terms of use", destination: terms).listRowBackground(palette.surface)
                    }
                    if let privacy = store.catalog.privacyPolicyURL {
                        Link("Privacy policy", destination: privacy).listRowBackground(palette.surface)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .centeredContent(maximumWidth: AppLayout.readingWidth)
        .navigationTitle("Purchases and subscriptions")
        .task { await store.loadProducts() }
        .manageSubscriptionsSheet(isPresented: $managingSubscriptions)
        .onChange(of: managingSubscriptions) { _, isPresented in
            if !isPresented { Task { await store.refreshEntitlements() } }
        }
        .alert(item: $notice) { notice in
            Alert(title: Text(LocalizedStringKey(notice.rawValue)), dismissButton: .default(Text("OK")))
        }
    }

    @ViewBuilder
    private var catalogSections: some View {
        switch store.catalogState {
        case .idle, .loading:
            ProgressView("Loading products…").listRowBackground(palette.surface)
        case .failed:
            retrySection("Products could not be loaded.")
        case .loaded(let products):
            ForEach(PurchaseProduct.Kind.allCases, id: \.self) { kind in
                let items = store.listedProducts.filter { $0.kind == kind && products[$0.id] != nil }
                if !items.isEmpty {
                    Section {
                        ForEach(items) { item in
                            if let product = products[item.id] {
                                productRow(product, kind: kind).listRowBackground(palette.surface)
                            }
                        }
                    } header: {
                        Text(kind == .subscription ? "Subscriptions" : "One-time purchases")
                    } footer: {
                        if kind == .subscription {
                            Text("Subscriptions renew automatically. Manage or cancel them in your App Store account.")
                        }
                    }
                }
            }
            if products.count < store.listedProducts.count {
                retrySection(products.isEmpty ? "No products are currently available." : "Some products are currently unavailable.")
            }
        }
    }

    private func retrySection(_ message: LocalizedStringKey) -> some View {
        Section {
            Text(message).foregroundStyle(palette.secondaryText).listRowBackground(palette.surface)
            Button("Retry") { Task { await store.loadProducts() } }.listRowBackground(palette.surface)
        }
    }

    private func productRow(_ product: Product, kind: PurchaseProduct.Kind) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: product.displayName).font(.headline)
            Text(verbatim: product.description).font(.subheadline).foregroundStyle(palette.secondaryText)
            if let subscription = product.subscription {
                let period = subscription.subscriptionPeriod.formatted(product.subscriptionPeriodFormatStyle)
                Text("\(product.displayPrice) / \(period)").font(.subheadline.weight(.medium))
            } else {
                Text(verbatim: product.displayPrice).font(.subheadline.weight(.medium))
            }
            if store.activeProductIDs.contains(product.id) {
                Label(kind == .subscription ? "Active subscription" : "Purchased", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(palette.success)
                    .accessibilityIdentifier("owned-\(product.id)")
            } else if store.operation == .purchase(product.id) {
                ProgressView("Processing purchase…")
            } else {
                Button(kind == .subscription ? "Subscribe" : "Buy once") {
                    Task { await buy(product.id) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.operation != nil || !store.canMakePayments)
                .accessibilityIdentifier("purchase-\(product.id)")
            }
        }
        .padding(.vertical, 4)
    }

    private func buy(_ id: String) async {
        do {
            switch try await store.purchase(id, using: { try await confirmPurchase($0) }) {
            case .completed: notice = .completed
            case .pending: notice = .pending
            case .cancelled: break
            }
        } catch StoreKitError.userCancelled {
        } catch PurchaseStore.PurchaseError.unverified {
            notice = .unverified
        } catch {
            notice = .failed
        }
    }

    private func restore() async {
        do {
            if let restored = try await store.restore() {
                notice = restored ? .restored : .nothingToRestore
            }
        } catch StoreKitError.userCancelled {
        } catch {
            notice = .restoreFailed
        }
    }
}
