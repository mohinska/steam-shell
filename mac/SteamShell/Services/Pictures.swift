import CoreGraphics
import Foundation
import ImageIO

/// Covers for the cards: kept on disk and in memory, made small before they are drawn, so that scrolling stays smooth.
actor Pictures {
    static let shared = Pictures()
    private var known: [URL: CGImage] = [:]

    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(memoryCapacity: 8 << 20, diskCapacity: 256 << 20,
                                   directory: URL.cachesDirectory.appending(path: "SteamShellCovers"))
        config.requestCachePolicy = .returnCacheDataElseLoad
        return URLSession(configuration: config)
    }()

    /// The first of the addresses that has a picture.
    func first(of urls: [URL]) async -> CGImage? {
        for url in urls {
            if let image = known[url] { return image }
            guard !Task.isCancelled else { return nil }
            guard let (data, response) = try? await Self.session.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200, let image = Self.small(data) else { continue }
            if known.count > 400 { known.removeAll() }
            known[url] = image
            return image
        }
        return nil
    }

    private static func small(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 720,
        ] as CFDictionary)
    }
}
