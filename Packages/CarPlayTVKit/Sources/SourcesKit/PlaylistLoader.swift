import Foundation

public enum PlaylistLoaderError: LocalizedError, Equatable {
    case httpStatus(Int)

    public var errorDescription: String? {
        switch self {
        case .httpStatus(let code): return "The playlist server answered with HTTP \(code)."
        }
    }
}

/// Loads an M3U playlist from a web address or a file picked in the Files app.
public enum PlaylistLoader {
    public static func load(from url: URL, streamName: String? = nil, session: URLSession = .shared, parser: M3UParser = M3UParser()) async throws -> [Channel] {
        let data: Data
        if url.isFileURL {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            data = try Data(contentsOf: url)
        } else {
            let (body, response) = try await session.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw PlaylistLoaderError.httpStatus(http.statusCode)
            }
            data = body
        }
        return try channels(from: String(decoding: data, as: UTF8.self), url: url, streamName: streamName, parser: parser)
    }

    /// A link to a single HLS stream becomes one channel; anything else is parsed as a list.
    static func channels(from text: String, url: URL, streamName: String? = nil, parser: M3UParser = M3UParser()) throws -> [Channel] {
        if !url.isFileURL, M3UParser.isHLSStream(text) {
            return [Channel(name: streamName ?? url.host ?? "Stream", streamURLs: [url])]
        }
        return try parser.parse(text, baseURL: url.isFileURL ? nil : url)
    }
}
