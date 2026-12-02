import SwiftUI

struct AppSheet<Content: View, Actions: ToolbarContent>: View {
    @Environment(\.appPalette) private var palette

    let title: LocalizedStringKey
    @ViewBuilder let content: () -> Content
    @ToolbarContentBuilder let actions: () -> Actions

    var body: some View {
        NavigationStack {
            content()
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(content: actions)
                .background(palette.background)
                .appBarAppearance(palette.navigationBar, for: .navigationBar)
        }
    }
}
