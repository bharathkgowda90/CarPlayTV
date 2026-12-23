import LibraryKit
import PlaybackKit
import SourcesKit
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var filter = Filter.all

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", live = "Live", movies = "Movies", series = "Series", imported = "On iPhone"
        var id: Self { self }

        func includes(_ channel: Channel) -> Bool {
            switch self {
            case .all: return true
            case .live: return channel.kind == .live
            case .movies: return channel.kind == .movie
            case .series: return channel.kind == .series
            case .imported: return false
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    header
                    CarDisplayPanel()
                        .padding(.horizontal, Theme.margin)
                    if model.contents.isEmpty && model.localVideos.isEmpty {
                        gettingStarted
                    } else {
                        filterBar
                        rows
                    }
                }
                .padding(.vertical, 12)
            }
            .background(Theme.night)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .refreshable { await model.reloadAll() }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            RoadMarkView(size: 24)
            Text("CarPlayTV").font(.signage(.title2))
            Spacer()
        }
        .foregroundStyle(Theme.reflective)
        .padding(.horizontal, Theme.margin)
        .accessibilityAddTraits(.isHeader)
    }

    private var gettingStarted: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add something to watch").font(.signage(.title3)).foregroundStyle(Theme.reflective)
            Text("Use your own playlist, Xtream account, or Jellyfin or Emby server. You can also import videos from this iPhone.")
                .foregroundStyle(Theme.secondaryText)
            Button("Add a source") { model.selectedTab = .sources }
                .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, Theme.margin)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(availableFilters) { item in
                    Button(item.rawValue) { filter = item }
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .foregroundStyle(filter == item ? Theme.night : Theme.reflective)
                        .background(filter == item ? Theme.reflective : Theme.surface, in: Capsule())
                        .accessibilityAddTraits(filter == item ? .isSelected : [])
                }
            }
            .padding(.horizontal, Theme.margin)
        }
    }

    /// Only offers filters that would show something.
    private var availableFilters: [Filter] {
        let kinds = Set(model.contents.flatMap { $0.groups.compactMap { $0.channels.first?.kind } })
        return Filter.allCases.filter { item in
            switch item {
            case .all: return true
            case .live: return kinds.contains(.live)
            case .movies: return kinds.contains(.movie)
            case .series: return kinds.contains(.series)
            case .imported: return !model.localVideos.isEmpty
            }
        }
    }

    @ViewBuilder
    private var rows: some View {
        if filter == .all {
            let resume = Array(model.library.continueWatching.prefix(12))
            if !resume.isEmpty {
                ShelfHeader(title: "Continue watching")
                shelf {
                    ForEach(resume) { entry in
                        ChannelLink(channel: entry.channel, list: resume.map(\.channel)) {
                            ChannelTile(channel: entry.channel, progress: entry.progress, width: 200)
                        }
                    }
                }
            }
            if !model.library.favorites.isEmpty {
                channelShelf("Favorites", model.library.favorites)
            }
        }
        if filter == .all || filter == .imported, !model.localVideos.isEmpty {
            channelShelf("On this iPhone", model.localVideos)
        }
        if filter != .imported {
            ForEach(model.contents) { content in
                if content.isLoading && content.groups.isEmpty {
                    ProgressView("Loading \(content.source.name)…")
                        .frame(maxWidth: .infinity, minHeight: 80)
                } else if let error = content.error {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(content.source.name) didn't load").font(.headline)
                        Text(error).foregroundStyle(Theme.secondaryText)
                        Button("Try again") { Task { await model.reload(content.source) } }
                            .frame(minHeight: 44)
                    }
                    .padding(.horizontal, Theme.margin)
                }
                ForEach(content.groups) { group in
                    if group.channels.contains(where: filter.includes) {
                        channelShelf(group.name, group.channels.filter(filter.includes))
                    }
                }
            }
        }
    }

    private func channelShelf(_ title: String, _ channels: [Channel]) -> some View {
        let visible = model.visibleChannels(channels)
        return VStack(alignment: .leading, spacing: 12) {
            NavigationLink {
                GroupView(title: title, channels: channels)
            } label: {
                ShelfHeader(title: title, count: visible.count)
            }
            .buttonStyle(TileButtonStyle())
            shelf {
                ForEach(visible.prefix(20)) { channel in
                    ChannelLink(channel: channel, list: visible) {
                        ChannelTile(channel: channel, width: ChannelTile.rowWidth(for: channel))
                    }
                }
            }
        }
    }

    private func shelf<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) { content() }
                .padding(.horizontal, Theme.margin)
        }
    }
}

struct ShelfHeader: View {
    let title: String
    var count: Int?

    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(.title3.bold()).foregroundStyle(Theme.reflective).lineLimit(1)
            if let count {
                Text("\(count)").font(.subheadline).foregroundStyle(Theme.secondaryText)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(.horizontal, Theme.margin)
        .contentShape(Rectangle())
    }
}

/// The car screen in miniature: what's on it now, shaped like a sign over the road.
struct CarDisplayPanel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "car.fill")
                Text(model.isCarConnected ? "Car display connected" : "Car display not connected")
                Spacer()
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.reflective)

            Spacer(minLength: 20)

            Text(title)
                .font(.signage(.title2))
                .foregroundStyle(Theme.reflective)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(Theme.reflective.opacity(0.85))
                .padding(.top, 4)

            HStack(spacing: 10) {
                if model.player.currentChannel != nil && !model.isMirroring {
                    panelButton(model.player.isPlaying ? "Pause" : "Play",
                                icon: model.player.isPlaying ? "pause.fill" : "play.fill") { model.player.togglePlayPause() }
                    panelButton("Car Mode", icon: "steeringwheel") { model.openCarMode() }
                } else {
                    panelButton("Mirror or cast", icon: "rectangle.on.rectangle") { model.selectedTab = .cast }
                }
            }
            .padding(.top, 16)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 190, alignment: .leading)
        .background(Theme.sign, in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 15)
                .strokeBorder(Theme.reflective.opacity(0.9), lineWidth: 2)
                .padding(5)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
    }

    private var title: String {
        if model.isMirroring { return "Mirroring this iPhone" }
        return model.player.currentChannel?.name ?? "Nothing playing"
    }

    private var subtitle: String {
        if !model.driveMonitor.isVideoAllowed { return "Moving: sound only" }
        if model.isMirroring { return "Everything on this screen shows in the car" }
        if model.player.currentChannel == nil {
            return model.isCarConnected ? "Pick something below" : "Connect to CarPlay, then open CarPlayTV in the car"
        }
        if let error = model.player.errorMessage { return error }
        if model.player.isLoading { return "Loading…" }
        return model.isCarConnected ? "On the car display" : "On this iPhone"
    }

    private func panelButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.sign)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(Theme.reflective, in: Capsule())
        }
        .buttonStyle(TileButtonStyle())
    }
}

struct SearchView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""

    var body: some View {
        NavigationStack {
            let results = model.search(query)
            List(results) { channel in
                ChannelRow(channel: channel, list: results).themedRow()
            }
            .themedList()
            .overlay {
                if query.isEmpty {
                    ContentUnavailableView("Search your sources", systemImage: "magnifyingglass",
                                           description: Text("Find channels, movies and series by name."))
                } else if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .navigationTitle("Search")
            .searchable(text: $query, prompt: "Channels, movies, series")
        }
    }
}
