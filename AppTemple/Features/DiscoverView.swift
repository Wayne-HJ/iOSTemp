import SwiftUI

struct DiscoverView: View {
    private let items = [
        GalleryItem(id: "dashboard", title: "Dashboard", summary: "See updates and key metrics in one place.", icon: "chart.bar.xaxis"),
        GalleryItem(id: "forms", title: "Forms", summary: "Collect information with reusable input forms.", icon: "list.bullet.clipboard", tintRole: \.supporting),
        GalleryItem(id: "messages", title: "Conversations", summary: "Keep text and media together in each conversation.", icon: "bubble.left.and.bubble.right", tintRole: \.highlighted),
        GalleryItem(id: "profile", title: "Personal details", summary: "Manage contact information and shipping addresses.", icon: "person.crop.rectangle", tintRole: \.warning),
        GalleryItem(id: "contact", title: "Contact information", summary: "Verify a phone number or email address.", icon: "envelope"),
        GalleryItem(id: "rewards", title: "Rewards", summary: "Find rewards in your system messages.", icon: "gift", tintRole: \.highlighted),
        GalleryItem(id: "media", title: "Media attachments", summary: "Share and preview photos, audio and videos.", icon: "photo.on.rectangle", tintRole: \.supporting),
        GalleryItem(id: "support", title: "Customer support", summary: "Get help in a support conversation.", icon: "headphones", tintRole: \.success)
    ]

    var body: some View {
        AdaptiveScrollPage { viewport in
            let count = viewport.fitsColumns(minimumWidth: 280, count: 3) ? 3
                : viewport.fitsColumns(minimumWidth: 280) ? 2 : 1
            VStack(alignment: .leading, spacing: 16) {
                Text("Featured").font(.title3.bold())
                CardCarousel(items: items.prefix(4),
                             cardWidth: min(viewport.contentWidth, count > 1 ? 264 : 220),
                             horizontalInset: 0) { item in
                    NavigationLink {
                        ContentDetailPage(detail: detail(for: item)).appPageTheme(.galleryDetail)
                    } label: {
                        ContentCard(item: item)
                    }
                }

                Text("All content").font(.title3.bold())
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: count),
                          spacing: 12) {
                    ForEach(items) { item in
                        NavigationLink {
                            ContentDetailPage(detail: detail(for: item)).appPageTheme(.galleryDetail)
                        } label: {
                            ContentRow(item: item)
                        }
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .navigationTitle("Discover")
    }
    private func detail(for item: GalleryItem) -> ContentDetail {
        var blocks = [ContentDetailBlock(id: "illustration", content: .illustration(item))]
        if item.id == "dashboard" {
            blocks.append(.init(id: "intro", content: .text(
                heading: Text("Weekly activity"),
                body: Text("Example data shows how to compare activity across five days.")
            )))
            blocks.append(.init(id: "records", content: .chart(.init(
                title: Text("Records created"), style: .bar, points: samplePoints([3, 7, 5, 9, 6])
            ))))
            blocks.append(.init(id: "messages", content: .chart(.init(
                title: Text("Messages received"), style: .line, points: samplePoints([4, 6, 5, 8, 10])
            ))))
        }
        return ContentDetail(title: Text(item.title), summary: Text(item.summary), blocks: blocks)
    }

    private func samplePoints(_ values: [Double]) -> [ContentDetailChart.Point] {
        values.enumerated().map { index, value in
            let day = String(index + 1)
            return .init(id: day, label: day, value: value)
        }
    }
}
