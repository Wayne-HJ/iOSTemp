import AVKit
import SwiftUI

struct AttachmentPreview: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var url: URL?
    @State private var failed = false
    let attachment: Attachment

    var body: some View {
        AppSheet(title: attachment.kind.label) {
            Group {
                if let url {
                    switch attachment.kind {
                    case .image: ImagePreview(url: url)
                    case .audio: AudioPreview(url: url)
                    case .video: MoviePreview(url: url)
                    }
                } else if failed {
                    UnavailableAttachment()
                } else {
                    ProgressView("Loading attachment")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } actions: {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .task(id: attachment.id) {
            do { url = try await store.mediaURL(for: attachment) }
            catch { failed = true }
        }
    }
}

extension MediaKind {
    var label: LocalizedStringKey {
        switch self {
        case .image: "Image"
        case .audio: "Audio"
        case .video: "Video"
        }
    }
}

private struct UnavailableAttachment: View {
    var body: some View {
        ContentUnavailableView {
            Label { Text(AppError.invalidMedia.label) } icon: {
                Image(systemName: "exclamationmark.circle")
            }
        }
    }
}

private struct ImagePreview: View {
    @State private var image: UIImage?
    @State private var failed = false
    let url: URL

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel("Image")
            } else if failed {
                UnavailableAttachment()
            } else {
                ProgressView()
            }
        }
        .task {
            let thumbnail = await Task.detached(priority: .userInitiated) {
                MediaThumbnail.load(from: url, maximumPixelSize: 2560)
            }.value
            if let thumbnail { image = UIImage(cgImage: thumbnail) }
            else { failed = true }
        }
    }
}

private struct MoviePreview: View {
    @State private var player: AVPlayer?
    @State private var failed = false
    let url: URL

    var body: some View {
        Group {
            if let player {
                VideoPlayer(player: player)
            } else if failed {
                UnavailableAttachment()
            } else {
                ProgressView()
            }
        }
        .task {
            let asset = AVURLAsset(url: url)
            do {
                guard try await asset.load(.isPlayable) else { throw AppError.invalidMedia }
                player = AVPlayer(playerItem: AVPlayerItem(asset: asset))
            } catch {
                failed = true
            }
        }
        .onDisappear { player?.pause() }
    }
}

private struct AudioPreview: View {
    @State private var player: AVAudioPlayer?
    @State private var failed = false
    let url: URL

    var body: some View {
        Group {
            if let player {
                TimelineView(.periodic(from: .now, by: 0.2)) { _ in
                    VStack(spacing: 20) {
                        Image(systemName: "waveform")
                            .font(.system(size: 54))
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)
                        ProgressView(value: player.currentTime, total: max(player.duration, 0.01))
                            .accessibilityLabel("Playback progress")
                        Button {
                            if player.isPlaying {
                                player.pause()
                            } else {
                                player.play()
                            }
                        } label: {
                            if player.isPlaying {
                                Label("Pause", systemImage: "pause.fill")
                            } else {
                                Label("Play", systemImage: "play.fill")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(32)
                }
            } else if failed {
                UnavailableAttachment()
            } else {
                ProgressView()
            }
        }
        .task {
            do { player = try AVAudioPlayer(contentsOf: url) }
            catch { failed = true }
        }
        .onDisappear { player?.stop() }
    }
}
