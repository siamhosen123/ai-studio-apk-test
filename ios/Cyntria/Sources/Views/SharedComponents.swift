import SwiftUI
import AVFoundation
import AVKit

struct CachedAsyncImage: View {
    let urlString: String
    var contentMode: ContentMode = .fill

    var body: some View {
        if let url = URL(string: urlString), urlString.hasPrefix("http") {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                case .failure:
                    placeholder
                case .empty:
                    placeholder
                        .overlay(ProgressView().tint(.white.opacity(0.4)).scaleEffect(0.75))
                @unknown default:
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        LinearGradient(
            colors: [Color(hex: 0x131A2D), Color(hex: 0x0C101D)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay(
            Image(systemName: "film")
                .font(.title3)
                .foregroundColor(.white.opacity(0.22))
        )
    }
}

struct PosterCard: View {
    let item: MediaItem
    let palette: CyntriaPalette
    var width: CGFloat = 122
    var rank: Int? = nil
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topLeading) {
                    CachedAsyncImage(urlString: item.posterUrl)
                        .frame(width: width, height: width * 1.48)
                        .clipped()
                        .cornerRadius(14)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(palette.border.opacity(0.7), lineWidth: 1)
                        )

                    HStack {
                        if !item.rating.isEmpty {
                            HStack(spacing: 3) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 9))
                                    .foregroundColor(.yellow)
                                Text(item.rating)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.68))
                            .cornerRadius(7)
                        }
                        Spacer()
                        if !item.languageBadge.isEmpty || !item.qualityBadge.isEmpty {
                            Text(!item.qualityBadge.isEmpty ? item.qualityBadge : item.languageBadge)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(palette.accent.opacity(0.88))
                                .cornerRadius(7)
                        }
                    }
                    .padding(6)

                    if let rank {
                        VStack {
                            Spacer()
                            HStack {
                                Text("\(rank)")
                                    .font(.system(size: 32, weight: .black, design: .rounded))
                                    .foregroundColor(.white)
                                    .shadow(color: .black.opacity(0.9), radius: 4, x: 0, y: 2)
                                    .padding(.leading, 8)
                                    .padding(.bottom, 2)
                                Spacer()
                            }
                        }
                    }
                }

                Text(item.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(width: width, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
    }
}

struct HeroBannerCarousel: View {
    let banners: [MediaItem]
    let palette: CyntriaPalette
    let isInWatchlist: (MediaItem) -> Bool
    let onPlay: (MediaItem) -> Void
    let onToggleWatchlist: (MediaItem) -> Void

    @State private var index = 0

    var body: some View {
        if banners.isEmpty { EmptyView() } else {
            TabView(selection: $index) {
                ForEach(Array(banners.enumerated()), id: \.offset) { idx, item in
                    ZStack(alignment: .bottomLeading) {
                        CachedAsyncImage(urlString: item.backdropUrl.isEmpty ? item.posterUrl : item.backdropUrl)
                            .frame(height: 360)
                            .frame(maxWidth: .infinity)
                            .clipped()

                        LinearGradient(
                            colors: [.clear, palette.background.opacity(0.45), palette.background],
                            startPoint: .top,
                            endPoint: .bottom
                        )

                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Text(item.mediaType.label.uppercased())
                                    .font(.system(size: 10, weight: .black))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(palette.accent)
                                    .foregroundColor(.white)
                                    .cornerRadius(6)

                                if !item.year.isEmpty {
                                    Text(item.year)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.9))
                                }
                                if !item.rating.isEmpty {
                                    HStack(spacing: 3) {
                                        Image(systemName: "star.fill").foregroundColor(.yellow)
                                        Text(item.rating).foregroundColor(.white)
                                    }
                                    .font(.system(size: 11, weight: .bold))
                                }
                            }

                            Text(item.title)
                                .font(.system(size: 22, weight: .black))
                                .foregroundColor(.white)
                                .lineLimit(2)

                            HStack(spacing: 10) {
                                Button(action: { onPlay(item) }) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "play.fill")
                                        Text("Play Now")
                                    }
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 10)
                                    .background(
                                        LinearGradient(colors: [palette.accent, palette.accentDark], startPoint: .leading, endPoint: .trailing)
                                    )
                                    .cornerRadius(22)
                                }

                                Button(action: { onToggleWatchlist(item) }) {
                                    HStack(spacing: 6) {
                                        Image(systemName: isInWatchlist(item) ? "checkmark" : "plus")
                                        Text(isInWatchlist(item) ? "In List" : "My List")
                                    }
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .background(Color.white.opacity(0.16))
                                    .cornerRadius(22)
                                }
                            }
                        }
                        .padding(16)
                    }
                    .cornerRadius(20)
                    .padding(.horizontal, 14)
                    .tag(idx)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))
            .frame(height: 360)
        }
    }
}

struct SportsMatchCard: View {
    let match: SportsMatch
    let palette: CyntriaPalette
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(match.league)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(palette.textSecondary)
                        .lineLimit(1)
                    Spacer()
                    Text(match.isLive ? "LIVE" : match.statusText)
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(match.isLive ? Color.red : palette.accentDark)
                        .cornerRadius(6)
                }
                HStack {
                    Text(match.homeTeam)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(palette.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    Text(match.scoreText)
                        .font(.system(size: 13, weight: .black))
                        .foregroundColor(palette.accent)
                    Spacer()
                    Text(match.awayTeam)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(palette.textPrimary)
                        .lineLimit(1)
                }
            }
            .padding(12)
            .frame(width: 250)
            .liquidGlass(palette, cornerRadius: 16)
        }
        .buttonStyle(.plain)
    }
}

struct CyntriaAVPlayerContainer: UIViewControllerRepresentable {
    let url: URL
    let headers: [String: String]
    let startSeconds: Double
    let subtitleCues: [SubtitleCue]
    var onProgress: ((Double, Double) -> Void)?
    var onFailure: ((String) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(onProgress: onProgress, onFailure: onFailure)
    }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.showsPlaybackControls = true
        controller.allowsPictureInPicturePlayback = true
        if #available(iOS 14.2, *) {
            controller.canStartPictureInPictureAutomaticallyFromInline = true
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
        context.coordinator.load(url: url, headers: headers, startSeconds: startSeconds, into: controller)
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        if context.coordinator.currentURL != url {
            context.coordinator.load(url: url, headers: headers, startSeconds: startSeconds, into: uiViewController)
        }
        context.coordinator.updateSubtitleCues(subtitleCues)
    }

    static func dismantleUIViewController(_ uiViewController: AVPlayerViewController, coordinator: Coordinator) {
        coordinator.teardown(controller: uiViewController)
    }

    final class Coordinator: NSObject {
        var currentURL: URL?
        private var player: AVPlayer?
        private var timeObserver: Any?
        private var statusObserver: NSKeyValueObservation?
        private var subtitleCues: [SubtitleCue] = []
        private var subtitleLabel: UILabel?
        private let onProgress: ((Double, Double) -> Void)?
        private let onFailure: ((String) -> Void)?

        init(onProgress: ((Double, Double) -> Void)?, onFailure: ((String) -> Void)?) {
            self.onProgress = onProgress
            self.onFailure = onFailure
        }

        func updateSubtitleCues(_ cues: [SubtitleCue]) {
            self.subtitleCues = cues
            if cues.isEmpty { subtitleLabel?.text = nil }
        }

        func load(url: URL, headers: [String: String], startSeconds: Double, into controller: AVPlayerViewController) {
            teardown(controller: controller)
            currentURL = url

            let options: [String: Any] = headers.isEmpty ? [:] : ["AVURLAssetHTTPHeaderFieldsKey": headers]
            let asset = AVURLAsset(url: url, options: options)
            let item = AVPlayerItem(asset: asset)
            item.preferredForwardBufferDuration = 12
            let avPlayer = AVPlayer(playerItem: item)
            avPlayer.automaticallyWaitsToMinimizeStalling = true
            controller.player = avPlayer
            self.player = avPlayer

            ensureSubtitleLabel(on: controller)

            statusObserver = item.observe(\.status, options: [.new]) { [weak self] observed, _ in
                DispatchQueue.main.async {
                    if observed.status == .failed {
                        self?.onFailure?(url.absoluteString)
                    } else if observed.status == .readyToPlay, startSeconds > 5 {
                        avPlayer.seek(to: CMTime(seconds: startSeconds, preferredTimescale: 600))
                    }
                }
            }

            let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
            timeObserver = avPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
                guard let self else { return }
                let sec = time.seconds
                let dur = avPlayer.currentItem?.duration.seconds ?? 0
                if sec.isFinite && sec > 0 {
                    self.onProgress?(sec, dur.isFinite ? dur : 0)
                }
                if !self.subtitleCues.isEmpty {
                    let active = self.subtitleCues.first { sec >= $0.start && sec <= $0.end }?.text
                    self.subtitleLabel?.text = active
                    self.subtitleLabel?.isHidden = (active == nil)
                } else {
                    self.subtitleLabel?.isHidden = true
                }
            }

            avPlayer.play()
        }

        private func ensureSubtitleLabel(on controller: AVPlayerViewController) {
            guard subtitleLabel == nil, let overlay = controller.contentOverlayView else { return }
            let lbl = UILabel()
            lbl.translatesAutoresizingMaskIntoConstraints = false
            lbl.numberOfLines = 0
            lbl.textAlignment = .center
            lbl.font = .systemFont(ofSize: 15, weight: .semibold)
            lbl.textColor = .white
            lbl.backgroundColor = UIColor.black.withAlphaComponent(0.65)
            lbl.layer.cornerRadius = 6
            lbl.layer.masksToBounds = true
            lbl.isHidden = true
            overlay.addSubview(lbl)
            NSLayoutConstraint.activate([
                lbl.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
                lbl.bottomAnchor.constraint(equalTo: overlay.bottomAnchor, constant: -24),
                lbl.leadingAnchor.constraint(greaterThanOrEqualTo: overlay.leadingAnchor, constant: 20),
                lbl.trailingAnchor.constraint(lessThanOrEqualTo: overlay.trailingAnchor, constant: -20)
            ])
            subtitleLabel = lbl
        }

        func teardown(controller: AVPlayerViewController) {
            if let obs = timeObserver, let p = player {
                p.removeTimeObserver(obs)
            }
            timeObserver = nil
            statusObserver?.invalidate()
            statusObserver = nil
            player?.pause()
            player = nil
            controller.player = nil
        }
    }
}
