import SwiftUI

struct GalleryItem: Identifiable {
    let id: String
    let title: LocalizedStringKey
    let summary: LocalizedStringKey
    let icon: String
    var tint: Color? = nil
    var tintRole: KeyPath<AppPalette, Color> = \.accent
    var imageName: String? = nil
}

struct CardArtwork: View {
    @Environment(\.appPalette) private var palette
    let item: GalleryItem

    var body: some View {
        let tint = item.tint ?? palette[keyPath: item.tintRole]
        GeometryReader { geometry in
            if let imageName = item.imageName {
                Image(imageName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
            } else {
                ZStack {
                    LinearGradient(colors: [tint.opacity(0.24), tint.opacity(0.07)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: item.icon)
                        .font(.system(size: geometry.size.height * 0.36, weight: .medium))
                        .foregroundStyle(tint)
                }
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

struct ContentCard: View {
    @Environment(\.appPalette) private var palette
    let item: GalleryItem

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CardArtwork(item: item).frame(height: 116)
            VStack(alignment: .leading, spacing: 5) {
                Text(item.title).font(.headline)
                Text(item.summary).font(.subheadline).foregroundStyle(palette.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

struct ContentRow: View {
    @Environment(\.appPalette) private var palette
    let item: GalleryItem

    var body: some View {
        HStack(spacing: 12) {
            CardArtwork(item: item)
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).font(.headline)
                Text(item.summary).font(.subheadline).foregroundStyle(palette.secondaryText)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.secondaryText)
                .accessibilityHidden(true)
        }
        .padding(12)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
    }
}
