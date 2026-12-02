import SwiftUI

enum AppLayout {
    static let widePageWidth: CGFloat = 1160
    static let readingWidth: CGFloat = 760
    static let formWidth: CGFloat = 680
}

struct AdaptiveViewport {
    let contentWidth: CGFloat
    let spacing: CGFloat
    let allowsColumns: Bool

    func fitsColumns(minimumWidth: CGFloat, count: Int = 2) -> Bool {
        allowsColumns && contentWidth >= minimumWidth * CGFloat(count) + spacing * CGFloat(count - 1)
    }
}

struct AdaptiveScrollPage<Content: View>: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var maximumWidth: CGFloat = AppLayout.widePageWidth
    @ViewBuilder let content: (AdaptiveViewport) -> Content

    var body: some View {
        GeometryReader { geometry in
            let horizontalMargin: CGFloat = sizeClass == .regular ? 24 : 16
            let viewport = AdaptiveViewport(
                contentWidth: max(0, min(geometry.size.width, maximumWidth) - 2 * horizontalMargin),
                spacing: horizontalMargin,
                allowsColumns: !typeSize.isAccessibilitySize
            )
            ScrollView {
                content(viewport)
                    .frame(width: viewport.contentWidth, alignment: .leading)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

extension View {
    func centeredContent(maximumWidth: CGFloat) -> some View {
        frame(maxWidth: maximumWidth)
            .frame(maxWidth: .infinity)
    }
}
