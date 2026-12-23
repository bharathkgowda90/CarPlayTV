import AVFoundation
import PlaybackKit
import SwiftUI
import UniformTypeIdentifiers

/// Sits above the tab bar while something is playing.
struct MiniPlayerBar: View {
    @Environment(AppModel.self) private var model
    let open: () -> Void

    var body: some View {
        let player = model.player
        if let channel = player.currentChannel {
            HStack(spacing: 4) {
                Button(action: open) {
                    HStack(spacing: 12) {
                        ArtworkView(channel: channel, fills: channel.kind != .live)
                            .frame(width: 56, height: 36)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(channel.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                                .foregroundStyle(Theme.reflective)
                            Text(status(player)).font(.caption).foregroundStyle(Theme.secondaryText).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("open-player")
                Button { player.togglePlayPause() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").frame(width: 44, height: 44)
                }
                .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
                Button { player.next() } label: {
                    Image(systemName: "forward.fill").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Next")
            }
            .font(.title3)
            .foregroundStyle(Theme.reflective)
            .buttonStyle(TileButtonStyle())
            .padding(8)
            .background(Theme.raised, in: RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
        }
    }

    private func status(_ player: PlayerController) -> String {
        if player.errorMessage != nil { return "Couldn't play" }
        if player.isLoading { return "Loading…" }
        return model.isCarConnected ? "On the car display" : "On this iPhone"
    }
}

struct PlayerScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var importingSubtitles = false
    @State private var subtitleError: String?

    var body: some View {
        let player = model.player
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    videoArea(player)
                    VStack(alignment: .leading, spacing: 24) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(player.currentChannel?.name ?? "Nothing playing")
                                .font(.signage(.title2)).foregroundStyle(Theme.reflective)
                            if let group = player.currentChannel?.group {
                                Text(group).foregroundStyle(Theme.secondaryText)
                            }
                            if let error = player.errorMessage {
                                Text(error).foregroundStyle(Theme.alert)
                            }
                        }
                        ScrubBar()
                        TransportControls(size: 64)
                        options(player)
                        upNext(player)
                    }
                    .padding(.horizontal, Theme.margin)
                }
                .padding(.bottom, 32)
            }
            .background(Theme.night)
            .navigationTitle("Now Playing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "chevron.down") }
                        .accessibilityLabel("Close")
                }
                if let channel = player.currentChannel {
                    ToolbarItem(placement: .primaryAction) {
                        let isFavorite = model.library.isFavorite(channel)
                        Button { model.library.toggleFavorite(channel) } label: {
                            Image(systemName: isFavorite ? "star.fill" : "star")
                        }
                        .accessibilityLabel(isFavorite ? "Remove from Favorites" : "Add to Favorites")
                    }
                }
            }
            .fileImporter(isPresented: $importingSubtitles,
                          allowedContentTypes: [UTType(filenameExtension: "srt") ?? .plainText, UTType(filenameExtension: "vtt") ?? .plainText, .plainText]) { result in
                guard case .success(let url) = result else { return }
                Task {
                    do { try await player.loadExternalSubtitles(from: url); subtitleError = nil }
                    catch { subtitleError = error.localizedDescription }
                }
            }
        }
    }

    /// Without Pro the paywall opens over the player. With Pro, the player has to finish
    /// closing first: iOS shows only one full-screen cover at a time.
    private func openCarMode() {
        guard model.pro.isPro else {
            model.openCarMode()
            return
        }
        dismiss()
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            model.openCarMode()
        }
    }

    private func videoArea(_ player: PlayerController) -> some View {
        ZStack {
            Color.black
            if !model.driveMonitor.isVideoAllowed {
                message("Moving: sound only", icon: "car.fill")
            } else if model.isCarConnected && player.engineKind == .software {
                message("Playing on the car display", icon: "car.fill")
            } else {
                VideoSurface(player: player)
            }
            if player.isLoading { ProgressView().tint(.white) }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
    }

    private func message(_ text: String, icon: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.largeTitle)
            Text(text).font(.headline)
        }
        .foregroundStyle(Theme.reflective)
    }

    @ViewBuilder
    private func options(_ player: PlayerController) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                Button(action: openCarMode) { optionLabel("Car Mode", icon: "steeringwheel") }
                Button {
                    player.setVideoGravity(player.videoGravity == .resizeAspectFill ? .resizeAspect : .resizeAspectFill)
                } label: {
                    player.videoGravity == .resizeAspectFill
                        ? optionLabel("Show whole picture", icon: "rectangle.arrowtriangle.2.inward")
                        : optionLabel("Fill the screen", icon: "rectangle.arrowtriangle.2.outward")
                }
                subtitleMenu(player)
                if player.audioTracks.count > 1 { audioMenu(player) }
                if let channel = player.currentChannel, channel.streamURLs.count > 1 {
                    Button { player.switchLine() } label: {
                        optionLabel("Line \(player.currentLineIndex + 1) of \(channel.streamURLs.count)", icon: "arrow.triangle.swap")
                    }
                }
            }
            .buttonStyle(TileButtonStyle())

            if let subtitleError { Text(subtitleError).font(.callout).foregroundStyle(Theme.alert) }
            if player.externalSubtitleName != nil {
                if model.pro.isPro {
                    Stepper(value: Binding(get: { player.subtitleOffset }, set: { player.subtitleOffset = $0 }), in: -30...30, step: 0.25) {
                        Text("Subtitle delay \(player.subtitleOffset, specifier: "%+.2f") s")
                    }
                } else {
                    Button("Adjust subtitle timing (Pro)") {
                        model.paywallReason = "Subtitle timing adjustment is part of CarPlayTV Pro."
                    }
                    .frame(minHeight: 44)
                }
            }
        }
    }

    private func optionLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.reflective)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
    }

    private func audioMenu(_ player: PlayerController) -> some View {
        Menu {
            ForEach(player.audioTracks) { track in
                Button { player.selectAudioTrack(id: track.id) } label: {
                    if track.id == player.selectedAudioTrackID { Label(track.name, systemImage: "checkmark") } else { Text(track.name) }
                }
            }
        } label: { optionLabel("Audio track", icon: "speaker.wave.2") }
    }

    private func subtitleMenu(_ player: PlayerController) -> some View {
        Menu {
            Button("Off") { player.selectSubtitleTrack(id: nil); player.clearExternalSubtitles() }
            ForEach(player.subtitleTracks) { track in
                Button { player.selectSubtitleTrack(id: track.id) } label: {
                    if track.id == player.selectedSubtitleTrackID { Label(track.name, systemImage: "checkmark") } else { Text(track.name) }
                }
            }
            Divider()
            Button("Load a subtitle file…") { importingSubtitles = true }
        } label: { optionLabel(player.externalSubtitleName ?? "Subtitles", icon: "captions.bubble") }
    }

    @ViewBuilder
    private func upNext(_ player: PlayerController) -> some View {
        if player.queue.count > 1, let index = player.currentIndex {
            let following = Array(player.queue[(index + 1)...].prefix(8))
            if !following.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Up next").font(.title3.bold()).foregroundStyle(Theme.reflective)
                    ForEach(following) { channel in
                        ChannelRow(channel: channel, list: player.queue)
                    }
                }
            }
        }
    }
}

/// Position for films and files; a live marker for channels.
struct ScrubBar: View {
    @Environment(AppModel.self) private var model
    @State private var scrubPosition: Double?

    var body: some View {
        let player = model.player
        if player.canSeek, let duration = player.duration {
            let position = min(scrubPosition ?? player.currentTime, duration)
            VStack(spacing: 2) {
                Slider(value: Binding(get: { position }, set: { scrubPosition = $0 }), in: 0...max(duration, 1)) { editing in
                    if !editing, let target = scrubPosition {
                        player.seek(to: target)
                        scrubPosition = nil
                    }
                }
                .tint(Theme.amber)
                .accessibilityLabel("Position")
                HStack {
                    Text(Format.time(position)).accessibilityIdentifier("elapsed")
                    Spacer()
                    Text("-" + Format.time(duration - position))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.secondaryText)
            }
        } else if player.isLive, player.isPlaying {
            Label("Live", systemImage: "dot.radiowaves.left.and.right")
                .font(.subheadline.bold())
                .foregroundStyle(Theme.amber)
        }
    }
}

struct TransportControls: View {
    @Environment(AppModel.self) private var model
    let size: CGFloat

    var body: some View {
        let player = model.player
        HStack(spacing: 0) {
            control("backward.end.fill", "Previous") { player.previous() }
            if player.canSeek { control("gobackward.15", "Back 15 seconds") { player.skip(by: -15) } }
            Button { player.togglePlayPause() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundStyle(Theme.night)
                    .frame(width: size, height: size)
                    .background(Theme.amber, in: Circle())
            }
            .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
            .frame(maxWidth: .infinity)
            if player.canSeek { control("goforward.15", "Forward 15 seconds") { player.skip(by: 15) } }
            control("forward.end.fill", "Next") { player.next() }
        }
        .buttonStyle(TileButtonStyle())
    }

    private func control(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(Theme.reflective)
                .frame(maxWidth: .infinity, minHeight: max(44, size))
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}
