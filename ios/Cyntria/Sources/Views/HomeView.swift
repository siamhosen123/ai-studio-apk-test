import SwiftUI

struct HomeView: View {
    @ObservedObject var store: CyntriaStore
    @ObservedObject var library: LocalLibraryStore
    @ObservedObject var theme: ThemeManager

    private let browseCategories = ["All", "Movies", "Series", "Anime", "Dramas", "Hindi Dubbed", "Bangla Dubbed", "Upcoming", "Live Sports"]

    var body: some View {
        let p = theme.palette
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                headerBar(p)
                categoryStrip(p)

                if store.selectedHomeTab == "All" {
                    allFeedContent(p)
                } else if store.selectedHomeTab == "Live Sports" {
                    sportsContent(p)
                } else {
                    filteredCategoryGrid(p)
                }
            }
            .padding(.bottom, 100)
        }
        .refreshable {
            await store.loadHome(force: true)
        }
    }

    private func headerBar(_ p: CyntriaPalette) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image("CyntriaLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30)
                    .cornerRadius(8)
                Text("Cyntria")
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(
                        LinearGradient(colors: [p.accent, p.accentDark], startPoint: .leading, endPoint: .trailing)
                    )
            }
            Spacer()
            Menu {
                ForEach(ContentSource.allCases) { src in
                    Button {
                        store.updateSource(src)
                    } label: {
                        HStack {
                            Text(src.label)
                            if store.selectedSource == src { Image(systemName: "checkmark") }
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "server.rack")
                    Text(store.selectedSource.label)
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(p.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .liquidGlass(p, cornerRadius: 14)
            }

            Button {
                store.currentTab = .explore
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(p.textPrimary)
                    .frame(width: 36, height: 36)
                    .liquidGlass(p, cornerRadius: 18)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func categoryStrip(_ p: CyntriaPalette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(browseCategories, id: \.self) { tab in
                    let active = store.selectedHomeTab == tab
                    Button {
                        store.selectHomeTab(tab)
                    } label: {
                        Text(tab)
                            .font(.system(size: 13, weight: active ? .bold : .medium))
                            .foregroundColor(active ? .white : p.textSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                active
                                ? AnyShapeStyle(LinearGradient(colors: [p.accent, p.accentDark], startPoint: .leading, endPoint: .trailing))
                                : AnyShapeStyle(p.chipBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 18)
                                    .stroke(active ? Color.clear : p.chipBorder, lineWidth: 1)
                            )
                            .cornerRadius(18)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private func allFeedContent(_ p: CyntriaPalette) -> some View {
        if store.homeLoading && store.homeFeed.sections.isEmpty {
            VStack(spacing: 14) {
                ProgressView("Loading Cyntria...")
                    .tint(p.accent)
                    .foregroundColor(p.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 320)
        } else if let err = store.homeError, store.homeFeed.sections.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.largeTitle)
                    .foregroundColor(p.accent)
                Text("Could not load catalog")
                    .font(.headline)
                    .foregroundColor(p.textPrimary)
                Text(err)
                    .font(.caption)
                    .foregroundColor(p.textSecondary)
                    .multilineTextAlignment(.center)
                Button("Retry") {
                    Task { await store.loadHome(force: true) }
                }
                .buttonStyle(.borderedProminent)
                .tint(p.accent)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        } else {
            HeroBannerCarousel(
                banners: store.homeFeed.banners,
                palette: p,
                isInWatchlist: { library.isInWatchlist($0) },
                onPlay: { store.openMediaDetail($0) },
                onToggleWatchlist: { library.toggleWatchlist($0) }
            )

            if !library.history.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Continue Watching")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(p.textPrimary)
                        .padding(.horizontal, 16)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(library.history.prefix(12)) { entry in
                                PosterCard(item: entry.item, palette: p, width: 118) {
                                    store.openMediaDetail(
                                        entry.item,
                                        season: entry.season,
                                        episode: entry.episode,
                                        resumeSeconds: entry.positionSeconds
                                    )
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }

            if !store.homeFeed.sportsMatches.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Live Sports")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(p.textPrimary)
                        .padding(.horizontal, 16)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(store.homeFeed.sportsMatches) { match in
                                SportsMatchCard(match: match, palette: p) {
                                    store.openSportsMatch(match)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }

            if !store.rankingItems.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Top 10 Trending")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(p.textPrimary)
                        .padding(.horizontal, 16)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(Array(store.rankingItems.prefix(10).enumerated()), id: \.element.id) { idx, item in
                                PosterCard(item: item, palette: p, width: 124, rank: idx + 1) {
                                    store.openMediaDetail(item)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }

            ForEach(store.homeFeed.sections) { section in
                VStack(alignment: .leading, spacing: 10) {
                    Text(section.title)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(p.textPrimary)
                        .padding(.horizontal, 16)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(section.items) { item in
                                PosterCard(item: item, palette: p) {
                                    store.openMediaDetail(item)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func sportsContent(_ p: CyntriaPalette) -> some View {
        if store.homeFeed.sportsMatches.isEmpty {
            Text("No live matches available right now.")
                .foregroundColor(p.textSecondary)
                .padding(24)
        } else {
            LazyVStack(spacing: 12) {
                ForEach(store.homeFeed.sportsMatches) { match in
                    SportsMatchCard(match: match, palette: p) {
                        store.openSportsMatch(match)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private func filteredCategoryGrid(_ p: CyntriaPalette) -> some View {
        if store.homeCategoryLoading && store.homeCategoryItems.isEmpty {
            ProgressView()
                .tint(p.accent)
                .frame(maxWidth: .infinity, minHeight: 240)
        } else {
            let cols = [GridItem(.adaptive(minimum: 112), spacing: 12)]
            LazyVGrid(columns: cols, spacing: 14) {
                ForEach(store.homeCategoryItems) { item in
                    PosterCard(item: item, palette: p, width: 110) {
                        store.openMediaDetail(item)
                    }
                }
            }
            .padding(.horizontal, 16)

            if !store.homeCategoryItems.isEmpty {
                Button {
                    Task { await store.loadMoreHomeCategory() }
                } label: {
                    HStack {
                        if store.homeCategoryLoading { ProgressView().tint(.white) }
                        Text(store.homeCategoryLoading ? "Loading..." : "Load More")
                            .fontWeight(.bold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .liquidGlass(p, cornerRadius: 14)
                    .foregroundColor(p.textPrimary)
                }
                .padding(.horizontal, 16)
            }
        }
    }
}
