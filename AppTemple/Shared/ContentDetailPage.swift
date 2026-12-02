import Charts
import SwiftUI

struct ContentDetail {
    let title: Text
    var summary: Text? = nil
    let blocks: [ContentDetailBlock]
}

struct ContentDetailBlock: Identifiable {
    enum Content {
        case text(heading: Text? = nil, body: Text)
        case image(ContentDetailImage)
        case illustration(GalleryItem)
        case chart(ContentDetailChart)
    }

    let id: String
    let content: Content
}

struct ContentDetailImage {
    enum Source {
        case asset(String)
        case attachment(Attachment)
    }

    let source: Source
    let description: Text
    var caption: Text? = nil
}

struct ContentDetailChart {
    enum Style { case bar, line }

    struct Point: Identifiable {
        let id: String
        let label: String
        let value: Double
    }

    let title: Text
    let style: Style
    let points: [Point]
}

struct ContentDetailPage: View {
    @Environment(\.appPalette) private var palette

    let detail: ContentDetail

    var body: some View {
        AdaptiveScrollPage(maximumWidth: AppLayout.readingWidth) { viewport in
            LazyVStack(alignment: .leading, spacing: 20) {
                if let summary = detail.summary {
                    summary.foregroundStyle(palette.secondaryText)
                }
                ForEach(detail.blocks) { block in
                    blockView(block.content, contentWidth: viewport.contentWidth)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(detail.title)
    }

    @ViewBuilder
    private func blockView(_ content: ContentDetailBlock.Content, contentWidth: CGFloat) -> some View {
        switch content {
        case let .text(heading, body):
            VStack(alignment: .leading, spacing: 6) {
                if let heading {
                    heading.font(.headline).accessibilityAddTraits(.isHeader)
                }
                body
            }
        case .image(let image):
            DetailImageBlock(model: image)
        case .illustration(let item):
            CardArtwork(item: item)
                .frame(height: 164)
                .clipShape(RoundedRectangle(cornerRadius: 16))
        case .chart(let chart):
            DetailChartBlock(model: chart, height: min(300, max(200, contentWidth * 0.4)))
        }
    }
}

private struct DetailImageBlock: View {
    @Environment(\.appPalette) private var palette

    let model: ContentDetailImage

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Group {
                switch model.source {
                case .asset(let name):
                    if let asset = UIImage(named: name) {
                        picture(Image(uiImage: asset))
                    } else {
                        unavailable
                    }
                case .attachment(let attachment):
                    MediaImageView(source: .attachment(attachment)) { phase in
                        switch phase {
                        case .image(let image): picture(image)
                        case .loading:
                            ProgressView("Loading attachment")
                                .frame(maxWidth: .infinity, minHeight: 140)
                        case .empty, .failed: unavailable
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            if let caption = model.caption {
                caption.font(.caption).foregroundStyle(palette.secondaryText)
            }
        }
    }

    private func picture(_ image: Image) -> some View {
        image
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: 420)
            .accessibilityLabel(model.description)
    }

    private var unavailable: some View {
        Label("Image unavailable", systemImage: "photo")
            .foregroundStyle(palette.secondaryText)
            .frame(maxWidth: .infinity, minHeight: 100)
            .background(palette.surface)
    }
}

private struct DetailChartBlock: View {
    @Environment(\.appPalette) private var palette

    let model: ContentDetailChart
    let height: CGFloat

    var body: some View {
        let points = model.points.filter { $0.value.isFinite }
        VStack(alignment: .leading, spacing: 12) {
            model.title.font(.headline).accessibilityAddTraits(.isHeader)
            if points.isEmpty {
                Text("No chart data").foregroundStyle(palette.secondaryText)
            } else {
                Chart(points) { point in
                    switch model.style {
                    case .bar:
                        BarMark(x: .value("Category", point.label), y: .value("Value", point.value))
                            .foregroundStyle(palette.accent)
                    case .line:
                        LineMark(x: .value("Category", point.label), y: .value("Value", point.value))
                            .foregroundStyle(palette.accent)
                        PointMark(x: .value("Category", point.label), y: .value("Value", point.value))
                            .foregroundStyle(palette.accent)
                    }
                }
                .frame(height: height)
                .accessibilityLabel(model.title)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}
