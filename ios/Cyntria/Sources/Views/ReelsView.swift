import SwiftUI
import AVFoundation
import AVKit

struct ReelsView: View {
    @ObservedObject var store: CyntriaStore
    @ObservedObject var library: LocalLibraryStore
    @ObservedObject var theme: ThemeManager

    @State private var currentReelId: String?
    @State private var isMuted: Bool = false

    var body: some View {
        let p = theme.palette
        ZStack {
            Color.black.ignoresSafeArea()

            if store.reelsLoading && store.reels.isEmpty {
                ProgressView("Loading Shorts...")
                    .tint(p.accent)
                    .foregroundColor(.white)
            } else if store.reels.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "play.rectangle.fill")
                        .font(.largeTitle)
                        .foregroundColor(p.accent)
                    Text("No trailers or shorts loaded")
                        .foregroundColor(.white.opacity(0.8))
                    Button("Reload") {
                        Task { await store.loadReels(reset: true) }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(p.accent)
                }
            } else {
                GeometryReader { geo in
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(store.reels.enumerated()), id: \.element.id) { idx, reel in
                                ReelPageCard(
                                    reel: reel,
                                    palette: p,
                                    isActive: currentReelId == reel.id || (currentReelId == nil && idx == 0),
                                    isMuted: isMuted,
                                    isInWatchlist: library.isInWatchlist(reelAsMedia(reel)),
                                    onToggleMute: { isMuted.toggle() },
                                    onToggleWatchlist: { library.toggleWatchlist(reelAsMedia(reel)) },
                                    onWatchFull: { store.openMediaDetail(reelAsMedia(reel)) }
                                )
                                .frame(width: geo.size.width, height: geo.size.height)
                                .onAppear {
                                    currentReelId = reel.id
                                    if idx >= store.reels.count - 3 {
                                        Task { await store.loadReels(reset: false) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .task {
            await store.ensureReelsLoaded()
        }
    }

    private func reelAsMedia(_ reel: ReelItem) -> MediaItem {
        MediaItem(
            id: reel.subjectId.isEmpty ? reel.id : reel.subjectId,
            title: reel.title,
            posterUrl: reel.posterUrl,
            backdropUrl: reel.posterUrl,
            mediaType: .movie,
            source: reel.source
        )
    }
}

private struct ReelPageCard: View {
    let reel: ReelItem
    let palette: CyntriaPalette
    let isActive: Bool
    let isMuted: Bool
    let isInWatchlist: Bool
    let onToggleMute: () -> Void
    let onToggleWatchlist: () -> Void
    let onWatchFull: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            if isActive, let url = URL(string: reel.videoUrl) {
                ReelInlinePlayerView(url: url, isMuted: isMuted)
            } else {
                CachedAsyncImage(urlString: reel.posterUrl)
                    .overlay(Color.black.opacity(0.35))
            }

            LinearGradient(
                colors: [.clear, .black.opacity(0.2), .black.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(reel.category.uppercased())
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(palette.accent)
                        .cornerRadius(6)

                    Text(reel.title)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(2)

                    if !reel.description.isEmpty {
                        Text(reel.description)
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.8))
                            .lineLimit(2)
                    }

                    Button(action: onWatchFull) {
                        HStack(spacing: 6) {
                            Image(systemName: "play.fill")
                            Text("Watch Full Title")
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(
                            LinearGradient(colors: [palette.accent, palette.accentDark], startPoint: .leading, endPoint: .trailing)
                        )
                        .cornerRadius(20)
                    }
                }

                Spacer()

                VStack(spacing: 16) {
                    Button(action: onToggleMute) {
                        VStack(spacing: 4) {
                            Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .font(.title3)
                            Text(isMuted ? "Muted" : "Sound")
                                .font(.caption2)
                        }
                        .foregroundColor(.white)
                    }

                    Button(action: onToggleWatchlist) {
                        VStack(spacing: 4) {
                            Image(systemName: isInWatchlist ? "checkmark.circle.fill" : "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(isInWatchlist ? palette.accent : .white)
                            Text("My List")
                                .font(.caption2)
                                .foregroundColor(.white)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
    }
}

private struct ReelInlinePlayerView: UIViewControllerRepresentable {
    let url: URL
    let isMuted: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let vc = AVPlayerViewController()
        vc.showsPlaybackControls = false
        vc.videoGravity = .resizeAspectFill
        context.coordinator.start(url: url, muted: isMuted, vc: vc)
        return vc
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        uiViewController.player?.isMuted = isMuted
    }

    static func dismantleUIViewController(_ uiViewController: AVPlayerViewController, coordinator: Coordinator) {
        coordinator.stop(vc: uiViewController)
    }

    final class Coordinator {
        private var player: AVPlayer?
        private var endObserver: Any?

        func start(url: URL, muted: Bool, vc: AVPlayerViewController) {
            let headers = ["User-Agent": MovieBoxDirectClient.chromeUserAgent, "Referer": MovieBoxDirectClient.defaultReferer]
            let asset = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
            let item = AVPlayerItem(asset: asset)
            let p = AVPlayer(playerItem: item)
            p.isMuted = muted
            p.play()
            endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { _ in
                p.seek(to: .zero)
                p.play()
            }
            player = p
            vc.player = p
        }

        func stop(vc: AVPlayerViewController) {
            if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
            endObserver = nil
            player?.pause()
            player = nil
            vc.player = nil
        }
    }
}
