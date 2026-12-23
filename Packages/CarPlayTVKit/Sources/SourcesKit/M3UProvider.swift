import Foundation

public struct M3UProvider: MediaProvider {
    public let url: URL
    public let sourceID: UUID?
    /// Used as the channel name when the link is a single stream.
    let name: String?
    let session: URLSession

    public init(url: URL, sourceID: UUID? = nil, name: String? = nil, session: URLSession = .shared) {
        self.url = url
        self.sourceID = sourceID
        self.name = name
        self.session = session
    }

    public func loadGroups() async throws -> [ChannelGroup] {
        var channels = try await PlaylistLoader.load(from: url, streamName: name, session: session)
        for index in channels.indices { channels[index].sourceID = sourceID }
        return ChannelGroup.grouping(channels, idPrefix: (sourceID?.uuidString ?? "") + "/")
    }
}
