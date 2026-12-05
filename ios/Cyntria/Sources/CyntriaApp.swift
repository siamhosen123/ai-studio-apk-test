import SwiftUI

@main
struct CyntriaApp: App {
    @StateObject private var store = CyntriaStore.shared
    @StateObject private var library = LocalLibraryStore.shared
    @StateObject private var theme = ThemeManager.shared
    @StateObject private var remoteConfig = RemoteConsoleService.shared

    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            let p = theme.palette
            ZStack {
                if showSplash {
                    CyntriaSplashView(palette: p)
                        .transition(.opacity)
                } else if remoteConfig.config?.maintenanceOn == true {
                    MaintenanceScreen(
                        message: remoteConfig.config?.maintenanceMessage ?? "Cyntria is undergoing maintenance. Please check back shortly.",
                        palette: p
                    ) {
                        Task { await remoteConfig.refresh() }
                    }
                } else {
                    mainShell(palette: p)
                }
            }
            .preferredColorScheme(p.isDark ? .dark : .light)
            .task {
                async let boot: Void = store.bootstrap()
                try? await Task.sleep(nanoseconds: 1_400_000_000)
                _ = await boot
                withAnimation(.easeOut(duration: 0.35)) {
                    showSplash = false
                }
            }
        }
    }

    @ViewBuilder
    private func mainShell(palette p: CyntriaPalette) -> some View {
        ZStack(alignment: .bottom) {
            Group {
                switch store.currentTab {
                case .home:
                    HomeView(store: store, library: library, theme: theme)
                case .explore:
                    ExploreView(store: store, library: library, theme: theme)
                case .tv:
                    TvView(store: store, theme: theme)
                case .reels:
                    ReelsView(store: store, library: library, theme: theme)
                case .downloads:
                    DownloadsView(store: store, library: library, theme: theme)
                case .profile:
                    ProfileView(store: store, library: library, theme: theme)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .cyntriaBackground(p)

            VStack(spacing: 8) {
                if let media = store.selectedMedia, store.miniPlayerMode {
                    miniPlayerBar(media: media, palette: p)
                        .padding(.horizontal, 12)
                }
                floatingTabBar(palette: p)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)
            }
        }
        .fullScreenCover(isPresented: Binding(
            get: { store.selectedMedia != nil && !store.miniPlayerMode },
            set: { shown in if !shown && !store.miniPlayerMode { store.closeDetail() } }
        )) {
            DetailPlayerView(store: store, library: library, theme: theme)
        }
        .fullScreenCover(item: $store.offlineVideo) { video in
            OfflinePlayerScreen(video: video, palette: p) {
                store.offlineVideo = nil
            }
        }
    }

    private func floatingTabBar(palette p: CyntriaPalette) -> some View {
        HStack(spacing: 2) {
            ForEach(MainTab.allCases) { tab in
                let active = store.currentTab == tab
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                        store.currentTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: active ? 17 : 15, weight: .semibold))
                        Text(tab.label)
                            .font(.system(size: 9.5, weight: active ? .bold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundColor(active ? p.accent : p.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        active
                        ? RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.accentSoft.opacity(0.8))
                        : RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .liquidGlass(p, cornerRadius: 22)
        .shadow(color: Color.black.opacity(0.35), radius: 14, x: 0, y: 6)
    }

    private func miniPlayerBar(media: MediaItem, palette p: CyntriaPalette) -> some View {
        HStack(spacing: 10) {
            CachedAsyncImage(urlString: media.posterUrl)
                .frame(width: 44, height: 32)
                .cornerRadius(6)
            VStack(alignment: .leading, spacing: 2) {
                Text(media.title)
                    .font(.caption.bold())
                    .foregroundColor(p.textPrimary)
                    .lineLimit(1)
                Text(store.isMovie ? "Tap to resume player" : "S\(store.selectedSeason) E\(store.selectedEpisode)")
                    .font(.caption2)
                    .foregroundColor(p.textSecondary)
            }
            Spacer()
            Button {
                store.miniPlayerMode = false
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.caption.bold())
                    .foregroundColor(p.accent)
                    .padding(8)
            }
            Button {
                store.closeDetail()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.bold())
                    .foregroundColor(p.textSecondary)
                    .padding(8)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .liquidGlass(p, cornerRadius: 16)
        .onTapGesture { store.miniPlayerMode = false }
    }
}

private struct CyntriaSplashView: View {
    let palette: CyntriaPalette
    @State private var pulse = false

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()
            VStack(spacing: 16) {
                Image("CyntriaLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .cornerRadius(24)
                    .scaleEffect(pulse ? 1.05 : 0.94)
                    .shadow(color: palette.accent.opacity(0.45), radius: 24)
                Text("Cyntria")
                    .font(.system(size: 32, weight: .black))
                    .foregroundStyle(
                        LinearGradient(colors: [palette.accent, palette.accentDark], startPoint: .leading, endPoint: .trailing)
                    )
                Text("MOVIES • LIVE TV • SHORTS")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(2.5)
                    .foregroundColor(palette.textSecondary)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

private struct MaintenanceScreen: View {
    let message: String
    let palette: CyntriaPalette
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wrench.and.screwdriver.fill")
                .font(.system(size: 48))
                .foregroundColor(palette.accent)
            Text("Maintenance")
                .font(.title2.bold())
                .foregroundColor(palette.textPrimary)
            Text(message)
                .font(.subheadline)
                .foregroundColor(palette.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            Button("Refresh Status", action: onRetry)
                .buttonStyle(.borderedProminent)
                .tint(palette.accent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cyntriaBackground(palette)
    }
}

private struct OfflinePlayerScreen: View {
    let video: DownloadedVideo
    let palette: CyntriaPalette
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            CyntriaAVPlayerContainer(
                url: LocalLibraryStore.downloadFileURL(video.localFileName),
                headers: [:],
                startSeconds: 0,
                subtitleCues: []
            )
            .ignoresSafeArea()

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.headline.bold())
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .background(Color.black.opacity(0.6))
                    .clipShape(Circle())
            }
            .padding(16)
        }
    }
}
