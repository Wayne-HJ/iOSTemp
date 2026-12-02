import SwiftUI

struct ScrollPanel<Content: View>: View {
    var axis: Axis.Set = .vertical
    var insets = EdgeInsets()
    var showsIndicators = true
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView(axis) {
            content().padding(insets)
        }
        .scrollIndicators(showsIndicators ? .automatic : .hidden)
    }
}

struct ItemList<Items: RandomAccessCollection, Row: View, EmptyState: View>: View where Items.Element: Identifiable {
    @Environment(\.appPalette) private var palette
    let items: Items
    var selection: Binding<Items.Element.ID?>? = nil
    @ViewBuilder let row: (Items.Element) -> Row
    @ViewBuilder let emptyState: () -> EmptyState

    var body: some View {
        List(selection: selection) {
            ForEach(items) { item in
                row(item).listRowBackground(palette.surface)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .overlay {
            if items.isEmpty { emptyState() }
        }
    }
}

struct CardCarousel<Items: RandomAccessCollection, Card: View>: View where Items.Element: Identifiable {
    let items: Items
    var cardWidth: CGFloat = 220
    var spacing: CGFloat = 12
    var horizontalInset: CGFloat = 16
    @ViewBuilder let card: (Items.Element) -> Card

    var body: some View {
        ScrollPanel(axis: .horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: spacing) {
                ForEach(items) { item in
                    card(item).frame(width: cardWidth)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, horizontalInset, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
    }
}
