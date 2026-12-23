import LibraryKit
import SourcesKit
import SwiftUI

/// Logo or poster. Without artwork, shows the first letters of the name.
struct ArtworkView: View {
    let channel: Channel
    var fills = false

    var body: some View {
        ZStack {
            Theme.raised
            if let url = channel.logoURL {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        if fills {
                            image.resizable().scaledToFill()
                        } else {
                            image.resizable().scaledToFit().padding(10)
                        }
                    } else {
                        monogram
                    }
                }
            } else {
                monogram
            }
        }
        .accessibilityHidden(true)
    }

    private var monogram: some View {
        Text(Self.initials(channel.name))
            .font(.signage(.title2, weight: .heavy))
            .foregroundStyle(Theme.secondaryText)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(8)
    }

    static func initials(_ name: String) -> String {
        let words = name.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        guard let first = words.first else { return "TV" }
        if first.count <= 4 { return first.uppercased() }
        return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }
}

/// Opens a series or plays an item, with the favorite action on long press.
struct ChannelLink<Label: View>: View {
    @Environment(AppModel.self) private var model
    let channel: Channel
    let list: [Channel]
    @ViewBuilder let label: () -> Label

    var body: some View {
        Group {
            if channel.isContainer {
                NavigationLink { SeriesView(series: channel) } label: { label() }
            } else {
                Button { model.play(channel, in: list) } label: { label() }
                    .contextMenu { FavoriteButton(channel: channel) }
            }
        }
        .buttonStyle(TileButtonStyle())
    }
}

struct FavoriteButton: View {
    @Environment(AppModel.self) private var model
    let channel: Channel

    var body: some View {
        let isFavorite = model.library.isFavorite(channel)
        Button {
            model.library.toggleFavorite(channel)
        } label: {
            Label(isFavorite ? "Remove from Favorites" : "Add to Favorites", systemImage: isFavorite ? "star.slash" : "star")
        }
    }
}

/// Artwork tile: wide for channels, poster-shaped for movies and series.
struct ChannelTile: View {
    @Environment(AppModel.self) private var model
    let channel: Channel
    var progress: Double?
    var width: CGFloat?

    private var isPoster: Bool { progress == nil && (channel.kind == .movie || channel.kind == .series) }

    var body: some View {
        let isCurrent = model.player.currentChannel?.id == channel.id
        VStack(alignment: .leading, spacing: 8) {
            Color.clear
                .aspectRatio(isPoster ? 2 / 3 : 16 / 10, contentMode: .fit)
                .overlay { ArtworkView(channel: channel, fills: channel.kind != .live) }
                .overlay(alignment: .bottom) {
                    if let progress {
                        ProgressView(value: progress).tint(Theme.amber).padding(8)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
                .overlay {
                    if isCurrent {
                        RoundedRectangle(cornerRadius: Theme.corner).strokeBorder(Theme.amber, lineWidth: 2.5)
                    }
                }
            Text(channel.name)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isCurrent ? Theme.amber : Theme.reflective)
                .lineLimit(1)
        }
        .frame(width: width ?? nil)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(channel.name)
        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
    }

    static func rowWidth(for channel: Channel) -> CGFloat {
        channel.kind == .movie || channel.kind == .series ? 112 : 156
    }
}

/// A list row: search results, episodes and what's up next.
struct ChannelRow: View {
    @Environment(AppModel.self) private var model
    let channel: Channel
    let list: [Channel]

    var body: some View {
        ChannelLink(channel: channel, list: list) {
            let isCurrent = model.player.currentChannel?.id == channel.id
            HStack(spacing: 14) {
                ArtworkView(channel: channel, fills: channel.kind != .live)
                    .frame(width: 72, height: 46)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 3) {
                    Text(channel.name)
                        .foregroundStyle(isCurrent ? Theme.amber : Theme.reflective)
                        .lineLimit(2)
                    if let detail {
                        Text(detail).font(.caption).foregroundStyle(Theme.secondaryText).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                if model.library.isFavorite(channel) {
                    Image(systemName: "star.fill").font(.caption).foregroundStyle(Theme.amber)
                        .accessibilityLabel("Favorite")
                }
                if channel.isContainer {
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Theme.secondaryText)
                } else {
                    HealthBadge(health: model.health[channel.id])
                }
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
    }

    private var detail: String? {
        if let entry = model.library.history.first(where: { $0.id == channel.id }),
           model.library.resumePosition(for: channel) != nil {
            return "\(Format.time(entry.duration - entry.position)) left"
        }
        if let duration = channel.durationSeconds { return Format.time(duration) }
        return channel.group
    }
}

/// Signal strength from the background check: more bars means a faster answer.
struct HealthBadge: View {
    let health: StreamHealth?

    var body: some View {
        if let health {
            if let latency = health.latencyMilliseconds {
                Image(systemName: "cellularbars", variableValue: latency < 300 ? 1 : latency < 800 ? 0.6 : 0.25)
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityLabel("Answers in \(latency) milliseconds")
            } else {
                Text("Offline").font(.caption).foregroundStyle(Theme.alert)
            }
        }
    }
}

/// Everything in one group, as a grid.
struct GroupView: View {
    @Environment(AppModel.self) private var model
    let title: String
    let channels: [Channel]

    var body: some View {
        let visible = model.visibleChannels(channels)
        let posters = visible.first.map { $0.kind == .movie || $0.kind == .series } ?? false
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: posters ? 100 : 150), spacing: 16, alignment: .top)], spacing: 20) {
                ForEach(visible) { channel in
                    ChannelLink(channel: channel, list: visible) { ChannelTile(channel: channel) }
                }
            }
            .padding(Theme.margin)
        }
        .background(Theme.night)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SeriesView: View {
    @Environment(AppModel.self) private var model
    let series: Channel
    @State private var seasons: [ChannelGroup] = []
    @State private var error: String?
    @State private var isLoading = true

    var body: some View {
        List {
            if let overview = series.overview, !overview.isEmpty {
                Text(overview).font(.callout).foregroundStyle(Theme.secondaryText)
                    .listRowBackground(Color.clear)
            }
            if let error { Text(error).foregroundStyle(Theme.alert).themedRow() }
            ForEach(seasons) { season in
                Section(season.name) {
                    ForEach(season.channels) { episode in
                        ChannelRow(channel: episode, list: seasons.flatMap(\.channels))
                    }
                }
                .themedRow()
            }
        }
        .themedList()
        .overlay { if isLoading { ProgressView() } }
        .navigationTitle(series.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            do { seasons = try await model.children(of: series) } catch { self.error = error.localizedDescription }
            isLoading = false
        }
    }
}

enum Format {
    static func time(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "--:--" }
        let total = max(0, Int(seconds.rounded()))
        let (h, m, s) = (total / 3600, (total % 3600) / 60, total % 60)
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}
