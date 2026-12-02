import SwiftUI

struct AddressList: View {
    @Environment(AppStore.self) private var store
    @Environment(\.appPalette) private var palette
    @State private var editing: Address?
    @State private var pendingDeletion: Address?
    @State private var error: AppError?

    private var addresses: [Address] { store.data?.addresses ?? [] }

    var body: some View {
        ItemList(items: addresses) { address in
            Button { editing = address } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(address.recipient).font(.headline)
                        if address.isDefault {
                            Text("Default").font(.caption.weight(.semibold)).foregroundStyle(.tint)
                        }
                    }
                    Text(address.street)
                    Text([address.locality, address.postalCode, address.country].filter { !$0.isEmpty }
                        .joined(separator: ", ")).foregroundStyle(palette.secondaryText)
                    Text(address.phone).foregroundStyle(palette.secondaryText)
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
            .swipeActions {
                Button(role: .destructive) { pendingDeletion = address } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
            .contextMenu {
                Button(role: .destructive) { pendingDeletion = address } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        } emptyState: {
            ContentUnavailableView {
                Label("No saved addresses", systemImage: "shippingbox")
            } actions: {
                Button("Add address") { editing = Address(isDefault: true) }
            }
        }
        .centeredContent(maximumWidth: AppLayout.formWidth)
        .navigationTitle("Shipping addresses")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { editing = Address(isDefault: addresses.isEmpty) } label: {
                    Label("Add address", systemImage: "plus")
                }
            }
        }
        .sheet(item: $editing) { AddressForm(address: $0).appPageTheme(.addressForm, inheritsParent: true) }
        .confirmationDialog("Delete address?", isPresented: Binding(
            get: { pendingDeletion != nil },
            set: { if !$0 { pendingDeletion = nil } }
        ), presenting: pendingDeletion) { address in
            Button("Delete", role: .destructive) {
                Task {
                    do { try await store.perform(.deleteAddress(address.id)) }
                    catch { self.error = error as? AppError ?? .storage }
                }
            }
        }
        .appErrorAlert($error)
    }
}

private struct AddressForm: View {
    @Environment(AppStore.self) private var store
    @State private var address: Address
    private let initialDefault: Bool

    init(address: Address) {
        _address = State(initialValue: address)
        initialDefault = address.isDefault
    }

    var body: some View {
        let isExisting = store.data?.addresses.contains(where: { $0.id == address.id }) == true
        FormSheet(title: isExisting ? "Edit address" : "Add address") {
            try await store.perform(.saveAddress(address))
        } fields: {
            Section("Recipient") {
                TextField("Full name", text: $address.recipient).textContentType(.name)
                TextField("Phone number", text: $address.phone)
                    .textContentType(.telephoneNumber).keyboardType(.phonePad)
            }
            Section("Address") {
                TextField("Street address", text: $address.street).textContentType(.streetAddressLine1)
                TextField("City or locality", text: $address.locality).textContentType(.addressCity)
                TextField("Postal code (optional)", text: $address.postalCode).textContentType(.postalCode)
                TextField("Country or region", text: $address.country).textContentType(.countryName)
                Toggle("Default address", isOn: $address.isDefault).disabled(initialDefault)
            }
        }
    }
}
