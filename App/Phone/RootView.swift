import SourcesKit
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var showPlayer = false
    @State private var openError: String?

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.selectedTab) {
            Tab("Home", systemImage: "play.tv", value: AppTab.home) { withMiniPlayer(HomeView()) }
            Tab("Search", systemImage: "magnifyingglass", value: AppTab.search) { withMiniPlayer(SearchView()) }
            Tab("Cast", systemImage: "rectangle.on.rectangle", value: AppTab.cast) { withMiniPlayer(CastView()) }
            Tab("Sources", systemImage: "list.bullet.rectangle", value: AppTab.sources) { withMiniPlayer(SourcesView()) }
            Tab("Settings", systemImage: "gearshape", value: AppTab.settings) { withMiniPlayer(SettingsView()) }
        }
        .tint(Theme.amber)
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $model.showCarMode) { CarModeView() }
        .fullScreenCover(isPresented: $showPlayer) {
            PlayerScreen()
                .sheet(isPresented: paywallBinding) { PaywallView(reason: model.paywallReason) }
        }
        .sheet(isPresented: paywallBinding) { PaywallView(reason: model.paywallReason) }
        .sheet(isPresented: .constant(!model.settings.hasAcceptedSafetyNotice)) { SafetyNoticeView() }
        .task { await model.reloadAll() }
        .onOpenURL(perform: open)
        .onReceive(NotificationCenter.default.publisher(for: .carPlayTVStopCasting)) { _ in
            model.stopCasting()
        }
        .alert("Couldn't open file", isPresented: .constant(openError != nil)) {
            Button("OK") { openError = nil }
        } message: {
            Text(openError ?? "")
        }
    }

    private func withMiniPlayer(_ content: some View) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            MiniPlayerBar { showPlayer = true }
        }
    }

    private var paywallBinding: Binding<Bool> {
        Binding(get: { model.paywallReason != nil }, set: { if !$0 { model.paywallReason = nil } })
    }

    /// Handles .m3u playlists and video files opened from Files or shared from other apps.
    private func open(_ url: URL) {
        let ext = url.pathExtension.lowercased()
        if ext == "m3u" || ext == "m3u8" {
            guard model.canAddSource else {
                model.paywallReason = "The free version includes one source. Upgrade to add more."
                return
            }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let copy = model.playlistsDirectory
            do {
                try FileManager.default.createDirectory(at: copy, withIntermediateDirectories: true)
                let destination = copy.appendingPathComponent(UUID().uuidString + "." + ext)
                try FileManager.default.copyItem(at: url, to: destination)
                let source = Source(name: url.deletingPathExtension().lastPathComponent, kind: .m3u(url: destination))
                Task { await model.addSource(source, password: nil) }
            } catch {
                openError = error.localizedDescription
            }
        } else if LocalFilesProvider.videoExtensions.contains(ext) {
            do { try model.importLocalVideo(from: url) } catch { openError = error.localizedDescription }
        }
    }
}

struct SafetyNoticeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            RoadMarkView(size: 56)
            Text("For passengers only").font(.signage(.title))
            Text("Never watch video while driving. When the car moves, the picture on the car display turns off and the sound keeps playing.")
            Text("CarPlayTV only plays what you add. It has no channels of its own, so use sources you have the right to watch.")
                .foregroundStyle(Theme.secondaryText)
            Spacer(minLength: 0)
            Button("I understand") { model.settings.hasAcceptedSafetyNotice = true }
                .buttonStyle(PrimaryButtonStyle())
        }
        .foregroundStyle(Theme.reflective)
        .padding(.horizontal, 28)
        .padding(.top, 48)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Theme.night)
        .interactiveDismissDisabled()
    }
}
