import CoreGraphics
import Foundation
import ImageIO

/// The wide picture of a game, turned into dots.
actor Art {
    static let shared = Art()
    static let cols = 240, rows = 72
    private var known: [Int: DotImage] = [:]

    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(memoryCapacity: 16 << 20, diskCapacity: 256 << 20,
                                   directory: URL.cachesDirectory.appending(path: "SteamShellArt"))
        config.requestCachePolicy = .returnCacheDataElseLoad
        return URLSession(configuration: config)
    }()

    func cached(_ id: Int) -> DotImage? { known[id] }

    /// Newer games keep their pictures at other addresses; then the one from the page of the store is used.
    func dots(_ id: Int, other: URL? = nil) async -> DotImage? {
        if let image = known[id] { return image }
        let base = "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/\(id)/"
        for url in [URL(string: base + "library_hero.jpg"), URL(string: base + "header.jpg"), other].compactMap({ $0 }) {
            guard !Task.isCancelled else { return nil }
            guard let (data, response) = try? await Self.session.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200, let image = Self.dots(from: data) else { continue }
            known[id] = image
            return image
        }
        return nil
    }

    static func dots(from data: Data) -> DotImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return dots(from: image, cols: cols, rows: rows)
    }

    static func dots(from image: CGImage, cols: Int, rows: Int) -> DotImage? {
        var gray = [UInt8](repeating: 0, count: cols * rows)
        let drawn = gray.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: cols, height: rows, bitsPerComponent: 8,
                                          bytesPerRow: cols, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .high
            // fills the whole grid, what does not fit is cut at the edges
            let scale = max(CGFloat(cols) / CGFloat(image.width), CGFloat(rows) / CGFloat(image.height))
            let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
            context.draw(image, in: CGRect(x: (CGFloat(cols) - size.width) / 2, y: (CGFloat(rows) - size.height) / 2,
                                           width: size.width, height: size.height))
            return true
        }
        return drawn ? DotImage.photo(cols: cols, rows: rows, gray: gray) : nil
    }
}
