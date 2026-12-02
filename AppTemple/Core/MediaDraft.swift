import CoreTransferable
import Foundation
import ImageIO
import UniformTypeIdentifiers

final class MediaDraft: Sendable {
    private static let maximumSize = 100_000_000

    let url: URL
    let kind: MediaKind
    let fileName: String

    private init(url: URL, kind: MediaKind, fileName: String) {
        self.url = url
        self.kind = kind
        self.fileName = fileName
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    static func importDocument(_ source: URL) throws -> MediaDraft {
        let accessing = source.startAccessingSecurityScopedResource()
        defer { if accessing { source.stopAccessingSecurityScopedResource() } }
        return try stage(source)
    }

    static func prepareAvatar(_ source: MediaDraft) throws -> MediaDraft {
        guard source.kind == .image, let image = MediaThumbnail.load(from: source.url, maximumPixelSize: 768) else {
            throw AppError.invalidMedia
        }
        let url = URL.temporaryDirectory.appending(component: UUID().uuidString).appendingPathExtension("jpg")
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw AppError.storage
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            try? FileManager.default.removeItem(at: url)
            throw AppError.storage
        }
        return MediaDraft(url: url, kind: .image, fileName: "avatar.jpg")
    }

    static func stage(_ source: URL, kind explicitlyProvidedKind: MediaKind? = nil) throws -> MediaDraft {
        let resources = try source.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard resources.isRegularFile == true, let size = resources.fileSize, size > 0 else {
            throw AppError.invalidMedia
        }
        guard size <= maximumSize else { throw AppError.mediaTooLarge }
        let extensionType = UTType(filenameExtension: source.pathExtension)
        let contentType = (try? source.resourceValues(forKeys: [.contentTypeKey]))?.contentType
        let kind = explicitlyProvidedKind ?? Self.kind(for: contentType) ?? Self.kind(for: extensionType)
        guard let kind else { throw AppError.invalidMedia }
        let fileExtension: String
        if Self.kind(for: extensionType) == kind {
            fileExtension = source.pathExtension.lowercased()
        } else {
            guard let contentType, Self.kind(for: contentType) == kind,
                  let resolvedExtension = contentType.preferredFilenameExtension else {
                throw AppError.invalidMedia
            }
            fileExtension = resolvedExtension
        }
        let displayName = source.deletingPathExtension().lastPathComponent + "." + fileExtension
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString).appendingPathExtension(fileExtension)
        do {
            try FileManager.default.copyItem(at: source, to: url)
            return MediaDraft(url: url, kind: kind, fileName: displayName)
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw AppError.storage
        }
    }

    private static func kind(for type: UTType?) -> MediaKind? {
        guard let type else { return nil }
        if type.conforms(to: .image) { return .image }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return .video }
        if type.conforms(to: .audio) { return .audio }
        return nil
    }
}

struct PickedMedia: Transferable {
    let draft: MediaDraft

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .image) { received in
            Self(draft: try MediaDraft.stage(received.file, kind: .image))
        }
        FileRepresentation(importedContentType: .movie) { received in
            Self(draft: try MediaDraft.stage(received.file, kind: .video))
        }
    }
}
