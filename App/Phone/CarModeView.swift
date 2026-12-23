import SourcesKit
import SwiftUI

/// Landscape remote for a phone in a dashboard mount: big targets, no video on the phone.
struct CarModeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GeometryReader { geometry in
            let isWide = geometry.size.width > geometry.size.height
            let layout = isWide ? AnyLayout(HStackLayout(spacing: 20)) : AnyLayout(VStackLayout(spacing: 20))
            layout {
                nowPlaying
                channelList.frame(maxWidth: isWide ? geometry.size.width * 0.42 : .infinity)
            }
            .padding(.horizontal, isWide ? 8 : Theme.margin)
            .padding(.vertical, 12)
        }
        .background(Theme.night)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            Self.rotate(to: .landscape)
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            Self.rotate(to: .portrait)
        }
    }

    private var nowPlaying: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label(model.isCarConnected ? "Car display connected" : "Car display not connected", systemImage: "car.fill")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.title3.bold()).frame(width: 56, height: 56)
                }
                .accessibilityLabel("Close Car Mode")
            }
            Spacer(minLength: 0)
            Text(model.player.currentChannel?.name ?? "Nothing playing")
                .font(.signage(.largeTitle))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            if let status {
                Text(status).font(.title3).foregroundStyle(Theme.reflective.opacity(0.85)).lineLimit(2)
            }
            Spacer(minLength: 0)
            TransportControls(size: 88)
        }
        .foregroundStyle(Theme.reflective)
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.sign, in: RoundedRectangle(cornerRadius: 24))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(Theme.reflective.opacity(0.9), lineWidth: 2.5)
                .padding(6)
                .allowsHitTesting(false)
        }
    }

    private var status: String? {
        if let error = model.player.errorMessage { return error }
        if model.player.isLoading { return "Loading…" }
        if !model.driveMonitor.isVideoAllowed { return "Moving: sound only" }
        return nil
    }

    private var channelList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(channels) { channel in
                        let isCurrent = channel.id == model.player.currentChannel?.id
                        Button { model.play(channel, in: channels) } label: {
                            Text(channel.name)
                                .font(.title3.weight(.semibold))
                                .lineLimit(2)
                                .foregroundStyle(isCurrent ? Theme.night : Theme.reflective)
                                .padding(.horizontal, 18)
                                .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
                                .background(isCurrent ? Theme.amber : Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                        }
                        .buttonStyle(TileButtonStyle())
                        .id(channel.id)
                    }
                }
            }
            .onAppear {
                if let id = model.player.currentChannel?.id { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private var channels: [Channel] {
        model.player.queue.isEmpty ? model.library.favorites.filter(\.isPlayable) : model.player.queue
    }

    private static func rotate(to orientations: UIInterfaceOrientationMask) {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.session.role == .windowApplication }
        scene?.requestGeometryUpdate(.iOS(interfaceOrientations: orientations)) { _ in }
    }
}
