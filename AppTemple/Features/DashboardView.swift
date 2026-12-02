import SwiftUI

struct DashboardView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.appPalette) private var palette
    @State private var addingRecord = false

    var body: some View {
        AdaptiveScrollPage { viewport in
            if let data = store.data {
                let layout = viewport.fitsColumns(minimumWidth: 320)
                    ? AnyLayout(HStackLayout(alignment: .top, spacing: viewport.spacing))
                    : AnyLayout(VStackLayout(alignment: .leading, spacing: viewport.spacing))
                layout {
                    overview(data)
                    records(data.records)
                }
            }
        }
        .navigationTitle("Home")
        .navigationDestination(for: AppStore.DashboardDestination.self) { destination in
            switch destination {
            case .addresses: AddressList().appPageTheme(.addresses)
            }
        }
        .sheet(isPresented: $addingRecord) { RecordForm().appPageTheme(.recordForm, inheritsParent: true) }
    }

    private func overview(_ data: AppData) -> some View {
        let showsMessages = store.configuration.hasTab(.messages)
        let showsAddresses = store.configuration.hasProfileItem(.addresses)
        return VStack(alignment: .leading, spacing: 16) {
            header(data.profile.nickname)
            if showsMessages || showsAddresses {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 142), spacing: 12)], spacing: 12) {
                    if showsMessages {
                        Button {
                            store.openMessages()
                        } label: {
                            MetricTile(title: "Unread messages", value: data.unreadCount, icon: "bubble.left", tint: palette.accent)
                        }
                        Button {
                            store.openMessages(thread: .system)
                        } label: {
                            MetricTile(title: "Available rewards", value: data.pendingRewards, icon: "gift", tint: palette.highlighted)
                        }
                    }
                    if showsAddresses {
                        NavigationLink(value: AppStore.DashboardDestination.addresses) {
                            MetricTile(title: "Saved addresses", value: data.addresses.count, icon: "mappin.and.ellipse", tint: palette.supporting)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func records(_ records: [DashboardRecord]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text("Recent records").font(.title3.bold())
                    Spacer()
                    newRecordButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Recent records").font(.title3.bold())
                    newRecordButton
                }
            }
            if records.isEmpty {
                Text("New records will appear here.")
                    .font(.subheadline)
                    .foregroundStyle(palette.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
            } else {
                ForEach(records) { record in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.title).font(.headline)
                        if !record.note.isEmpty {
                            Text(record.note).foregroundStyle(palette.secondaryText)
                        }
                        Text(record.createdAt, style: .date)
                            .font(.caption)
                            .foregroundStyle(palette.secondaryText)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var newRecordButton: some View {
        Button { addingRecord = true } label: {
            Label("New record", systemImage: "plus")
        }
        .buttonStyle(.bordered)
    }

    private func header(_ name: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "rectangle.3.group")
                .font(.title2)
                .accessibilityHidden(true)
            if name.isEmpty {
                Text("Overview").font(.title.bold())
            } else {
                Text("Welcome, \(name)").font(.title.bold())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(palette.headerText)
        .padding(22)
        .background(
            LinearGradient(colors: [palette.headerStart, palette.headerEnd],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 22)
        )
    }
}

private struct MetricTile: View {
    @Environment(\.appPalette) private var palette
    let title: LocalizedStringKey
    let value: Int
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(value, format: .number)
                .font(.title2.bold())
            Text(title)
                .font(.subheadline)
                .foregroundStyle(palette.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

private struct RecordForm: View {
    @Environment(AppStore.self) private var store
    @State private var title = ""
    @State private var note = ""

    var body: some View {
        FormSheet(title: "New record", canSave: !title.trimmed.isEmpty) {
            try await store.perform(.addRecord(title: title, note: note))
        } fields: {
            Section {
                TextField("Title", text: $title)
                TextField("Notes (optional)", text: $note, axis: .vertical)
                    .lineLimit(3...6)
            }
        }
    }
}
