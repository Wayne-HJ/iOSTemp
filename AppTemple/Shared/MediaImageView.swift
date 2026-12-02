import SwiftUI

enum MediaImageSource: Equatable {
    case file(URL)
    case attachment(Attachment)
}

enum MediaImagePhase {
    case empty, loading, failed
    case image(Image)
}

struct MediaImageView<Content: View>: View {
    @Environment(AppStore.self) private var store: AppStore?
    @State private var loaded: (source: MediaImageSource, phase: MediaImagePhase)?

    let source: MediaImageSource?
    var maximumPixelSize = 1600
    @ViewBuilder let content: (MediaImagePhase) -> Content

    private var phase: MediaImagePhase {
        guard let source else { return .empty }
        guard let loaded, loaded.source == source else { return .loading }
        return loaded.phase
    }

    var body: some View {
        content(phase)
            .task(id: source) { await load() }
    }

    @MainActor
    private func load() async {
        guard let source else {
            loaded = nil
            return
        }
        do {
            let url: URL
            switch source {
            case .file(let file):
                url = file
            case .attachment(let attachment):
                guard attachment.kind == .image, let store else { throw AppError.invalidMedia }
                url = try await store.mediaURL(for: attachment)
            }
            let size = maximumPixelSize
            let thumbnail = await Task.detached(priority: .userInitiated) {
                MediaThumbnail.load(from: url, maximumPixelSize: size)
            }.value
            try Task.checkCancellation()
            guard let thumbnail else { throw AppError.invalidMedia }
            loaded = (source, .image(Image(uiImage: UIImage(cgImage: thumbnail))))
        } catch {
            if !Task.isCancelled { loaded = (source, .failed) }
        }
    }
}
