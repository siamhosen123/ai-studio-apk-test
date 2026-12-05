import Foundation
import SwiftUI

enum MainTab: Int, CaseIterable, Identifiable {
    case home, explore, tv, reels, downloads, profile

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .home: return "Home"
        case .explore: return "Search"
        case .tv: return "Live TV"
        case .reels: return "Shorts"
        case .downloads: return "Downloads"
        case .profile: return "Profile"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .explore: return "safari.fill"
        case .tv: return "tv.fill"
        case .reels: return "play.rectangle.fill"
        case .downloads: return "arrow.down.circle.fill"
        case .profile: return "person.crop.circle.fill"
        }
    }
}

@MainActor
final class CyntriaStore: ObservableObject {
    static let shared = CyntriaStore()

    @Published var currentTab: MainTab = .home

    // Preferences
    @Published var selectedSource: ContentSource = .all
    @Published var selectedLanguage: ContentLanguage = .en
    @Published var safeMode: Bool = true

    // Home state
    @Published var selectedHomeTab: String = "All"
    @Published var homeFeed: HomeFeed = HomeFeed()
    @Published var homeLoading: Bool = true
    @Published var homeError: String?
    @Published var rankingItems: [MediaItem] = []
    @Published var homeCategoryItems: [MediaItem] = []
    @Published var homeCategoryLoading: Bool = false
    @Published var homeCategoryPage: Int = 1

    // Explore state
    @Published var searchQuery: String = ""
    @Published var suggestions: [String] = []
    @Published var hotSearches: [String] = []
    @Published var filterOptions: FilterOptions = FilterOptions()
    @Published var selectedExploreCategory: String = "movies"
    @Published var selectedGenre: String = "All"
    @Published var selectedYear: String = "All"
    @Published var selectedPlatform: String? = nil
    @Published var exploreTitle: String = "Discover Catalog"
    @Published var exploreItems: [MediaItem] = []
    @Published var exploreLoading: Bool = false
    @Published var explorePage: Int = 1
    @Published var exploreCanLoadMore: Bool = true

    // Reels state
    @Published var reels: [ReelItem] = []
    @Published var reelsLoading: Bool = false
    @Published var reelsPage: Int = 1

    // Live TV state
    @Published var tvChannels: [TvChannel] = []
    @Published var tvLoading: Bool = false
    @Published var activeTvChannel: TvChannel? = nil

    // Detail / Player state
    @Published var selectedMedia: MediaItem? = nil
    @Published var mediaDetail: MediaDetail? = nil
    @Published var detailLoading: Bool = false
    @Published var isMovie: Bool = true
    @Published var selectedSeason: Int = 1
    @Published var selectedEpisode: Int = 1
    @Published var streams: [StreamOption] = []
    @Published var selectedStream: StreamOption? = nil
    @Published var failedStreamUrls: Set<String> = []
    @Published var captions: [CaptionTrack] = []
    @Published var selectedCaption: CaptionTrack? = nil
    @Published var subtitleCues: [SubtitleCue] = []
    @Published var streamLoading: Bool = false
    @Published var streamError: String? = nil
    @Published var resumePositionSeconds: Double = 0
    @Published var miniPlayerMode: Bool = false
    @Published var activeStaffDetail: StaffDetail? = nil

    // Offline playback
    @Published var offlineVideo: DownloadedVideo? = nil

    // Adult PIN state
    @Published var adultPin: String {
        didSet { UserDefaults.standard.set(adultPin, forKey: "cyntria_adult_pin") }
    }

    private let direct = MovieBoxDirectClient.shared
    private let s2 = Server2Client.shared

    private init() {
        self.adultPin = UserDefaults.standard.string(forKey: "cyntria_adult_pin") ?? ""
        if let rawSrc = UserDefaults.standard.string(forKey: "cyntria_source"),
           let src = ContentSource(rawValue: rawSrc) {
            self.selectedSource = src
        }
        if let rawLang = UserDefaults.standard.string(forKey: "cyntria_lang"),
           let lang = ContentLanguage(rawValue: rawLang) {
            self.selectedLanguage = lang
        }
        if UserDefaults.standard.object(forKey: "cyntria_safe_mode") != nil {
            self.safeMode = UserDefaults.standard.bool(forKey: "cyntria_safe_mode")
        }
    }

    func bootstrap() async {
        await RemoteConsoleService.shared.refresh()
        await loadHome(force: false)
        await loadExploreMetadata()
        await loadExploreCatalog(reset: true)
    }

    func updateSource(_ src: ContentSource) {
        selectedSource = src
        UserDefaults.standard.set(src.rawValue, forKey: "cyntria_source")
        Task {
            await loadHome(force: true)
            await loadExploreCatalog(reset: true)
        }
    }

    func updateLanguage(_ lang: ContentLanguage) {
        selectedLanguage = lang
        UserDefaults.standard.set(lang.rawValue, forKey: "cyntria_lang")
        Task { await loadHome(force: true) }
    }

    func updateSafeMode(_ safe: Bool) {
        safeMode = safe
        UserDefaults.standard.set(safe, forKey: "cyntria_safe_mode")
        Task {
            await loadHome(force: true)
            await loadExploreMetadata()
            await loadExploreCatalog(reset: true)
        }
    }

    func loadHome(force: Bool = false) async {
        if !force && (!homeFeed.banners.isEmpty || !homeFeed.sections.isEmpty) { return }
        homeLoading = homeFeed.sections.isEmpty
        homeError = nil
        do {
            async let feedTask = direct.getHome(lang: selectedLanguage.rawValue, safeMode: safeMode)
            async let rankTask = (try? await direct.getRanking(page: 1, lang: selectedLanguage.rawValue, safeMode: safeMode)) ?? []
            async let s2Task = s2.home()

            var feed = try await feedTask
            let rank = await rankTask
            let s2Items = await s2Task

            if !s2Items.isEmpty {
                let s2Filtered = safeMode ? s2Items.filter { CinePulseJsonParser.isSafeText($0.title) } : s2Items
                if !s2Filtered.isEmpty {
                    let s2Section = HomeSection(id: "s2_new", title: "Fresh Server 2 Picks", items: s2Filtered)
                    if selectedSource == .movielinkbd {
                        feed.sections = [s2Section]
                        feed.banners = Array(s2Filtered.prefix(6))
                    } else if selectedSource == .all {
                        feed.sections.insert(s2Section, at: min(1, feed.sections.count))
                    }
                }
            }
            homeFeed = feed
            rankingItems = rank
            homeLoading = false
        } catch {
            homeLoading = false
            if homeFeed.sections.isEmpty {
                homeError = error.localizedDescription
            }
        }
    }

    func selectHomeTab(_ tab: String) {
        selectedHomeTab = tab
        if tab == "All" || tab == "Live Sports" {
            homeCategoryItems = []
            homeCategoryLoading = false
            return
        }
        Task {
            homeCategoryLoading = true
            homeCategoryPage = 1
            let items = await fetchHomeCategoryPage(tab: tab, page: 1)
            homeCategoryItems = items
            homeCategoryLoading = false
        }
    }

    func loadMoreHomeCategory() async {
        guard !homeCategoryLoading else { return }
        homeCategoryLoading = true
        let next = homeCategoryPage + 1
        let items = await fetchHomeCategoryPage(tab: selectedHomeTab, page: next)
        var seen = Set(homeCategoryItems.map { $0.id })
        let fresh = items.filter { seen.insert($0.id).inserted }
        homeCategoryItems.append(contentsOf: fresh)
        homeCategoryPage = next
        homeCategoryLoading = false
    }

    private func fetchHomeCategoryPage(tab: String, page: Int) async -> [MediaItem] {
        let lang = selectedLanguage.rawValue
        switch tab {
        case "Upcoming":
            return (try? await direct.getUpcoming(page: page, lang: lang, safeMode: safeMode)) ?? []
        case "Hindi Dubbed":
            let res = (try? await direct.search(keyword: "[Hindi]", page: page, lang: lang, safeMode: safeMode)) ?? []
            return res.filter { $0.mediaType != .short }
        case "Bangla Dubbed":
            async let b1 = (try? await direct.search(keyword: "Bangla", page: page, lang: lang, safeMode: safeMode)) ?? []
            async let b2 = (try? await direct.search(keyword: "[Bengali]", page: page, lang: lang, safeMode: safeMode)) ?? []
            let combined = await (b1 + b2)
            var seen = Set<String>()
            return combined.filter { $0.mediaType != .short && seen.insert($0.id).inserted }
        case "Anime":
            return (try? await direct.filter(category: "anime", genre: "", year: "", page: page, lang: lang, safeMode: safeMode, country: "Japan")) ?? []
        case "Dramas":
            return (try? await direct.filter(category: "tv", genre: "Drama", year: "", page: page, lang: lang, safeMode: safeMode)) ?? []
        case "Series":
            return (try? await direct.filter(category: "tv", genre: "", year: "", page: page, lang: lang, safeMode: safeMode)) ?? []
        default:
            return (try? await direct.filter(category: "movies", genre: "", year: "", page: page, lang: lang, safeMode: safeMode)) ?? []
        }
    }

    func loadExploreMetadata() async {
        async let hot = (try? await direct.getHotSearch(lang: selectedLanguage.rawValue, safeMode: safeMode)) ?? []
        async let opts = (try? await direct.getFilterOptions(lang: selectedLanguage.rawValue, safeMode: safeMode)) ?? FilterOptions()
        hotSearches = await hot
        filterOptions = await opts
    }

    func updateSearchQuery(_ q: String) {
        searchQuery = q
        let trimmed = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            suggestions = []
            return
        }
        Task {
            suggestions = (try? await direct.suggest(keyword: trimmed, lang: selectedLanguage.rawValue, safeMode: safeMode)) ?? []
        }
    }

    func executeSearch(_ customQuery: String? = nil) {
        let q = (customQuery ?? searchQuery).trimmingCharacters(in: .whitespacesAndNewlines)
        searchQuery = q
        if q.isEmpty {
            Task { await loadExploreCatalog(reset: true) }
            return
        }
        LocalLibraryStore.shared.addSearchQuery(q)
        suggestions = []
        exploreTitle = "Results for \"\(q)\""
        Task {
            exploreLoading = true
            async let s1 = (try? await direct.search(keyword: q, page: 1, lang: selectedLanguage.rawValue, safeMode: safeMode)) ?? []
            async let s2Res = s2.search(query: q)
            let r1 = await s1
            let r2 = safeMode ? (await s2Res).filter { CinePulseJsonParser.isSafeText($0.title) } : await s2Res
            var seen = Set<String>()
            let combined = (selectedSource == .movielinkbd ? r2 : (selectedSource == .moviebox ? r1 : (r1 + r2)))
                .filter { seen.insert("\($0.source):\($0.id)").inserted }
            exploreItems = combined
            exploreCanLoadMore = false
            exploreLoading = false
        }
    }

    func selectPlatform(_ key: String?, label: String) {
        selectedPlatform = key
        exploreTitle = key == nil ? "Discover Catalog" : label
        Task { await loadExploreCatalog(reset: true) }
    }

    func updateExploreFilter(category: String? = nil, genre: String? = nil, year: String? = nil) {
        if let category { selectedExploreCategory = category }
        if let genre { selectedGenre = genre }
        if let year { selectedYear = year }
        selectedPlatform = nil
        exploreTitle = "Discover Catalog"
        Task { await loadExploreCatalog(reset: true) }
    }

    func loadExploreCatalog(reset: Bool) async {
        let targetPage = reset ? 1 : explorePage + 1
        exploreLoading = reset
        let items: [MediaItem]
        if let platform = selectedPlatform {
            items = (try? await direct.getPlatformCatalog(platform: platform, page: targetPage, lang: selectedLanguage.rawValue, safeMode: safeMode)) ?? []
        } else if selectedSource == .movielinkbd {
            let s2Items = await s2.catalog(kind: selectedExploreCategory, page: targetPage)
            items = safeMode ? s2Items.filter { CinePulseJsonParser.isSafeText($0.title) } : s2Items
        } else {
            items = (try? await direct.filter(
                category: selectedExploreCategory,
                genre: selectedGenre,
                year: selectedYear,
                page: targetPage,
                lang: selectedLanguage.rawValue,
                safeMode: safeMode
            )) ?? []
        }
        if reset {
            exploreItems = items
        } else {
            var seen = Set(exploreItems.map { $0.id })
            exploreItems.append(contentsOf: items.filter { seen.insert($0.id).inserted })
        }
        explorePage = targetPage
        exploreCanLoadMore = !items.isEmpty
        exploreLoading = false
    }

    func ensureReelsLoaded() async {
        if !reels.isEmpty { return }
        await loadReels(reset: true)
    }

    func loadReels(reset: Bool) async {
        reelsLoading = reset
        let target = reset ? 1 : reelsPage + 1
        let items = await direct.getReels(page: target, lang: selectedLanguage.rawValue, safeMode: safeMode)
        if reset {
            reels = items
        } else {
            var seen = Set(reels.map { $0.videoUrl })
            reels.append(contentsOf: items.filter { seen.insert($0.videoUrl).inserted })
        }
        reelsPage = target
        reelsLoading = false
    }

    func ensureTvLoaded() async {
        if !tvChannels.isEmpty { return }
        tvLoading = true
        let list = await TvChannelsService.shared.load()
        tvChannels = list
        tvLoading = false
        let withLogos = await TvChannelsService.shared.withLogos(list)
        tvChannels = withLogos
    }

    func openTvChannel(_ channel: TvChannel) {
        activeTvChannel = channel
        let streams = channel.sources.enumerated().map { idx, src in
            var h: [String: String] = [:]
            if !src.userAgent.isEmpty { h["User-Agent"] = src.userAgent }
            if !src.referer.isEmpty { h["Referer"] = src.referer }
            return StreamOption(id: "tv_\(idx)", label: src.quality, quality: src.quality, url: src.url, format: "HLS", headers: h)
        }
        let item = MediaItem(
            id: channel.id,
            title: channel.name,
            posterUrl: channel.logo,
            backdropUrl: channel.logo,
            mediaType: .movie,
            source: "livetv",
            languageBadge: channel.group
        )
        selectedMedia = item
        mediaDetail = MediaDetail(item: item, synopsis: "Live TV • \(channel.group)", streams: streams)
        detailLoading = false
        isMovie = true
        self.streams = streams
        selectedStream = streams.first
        failedStreamUrls = []
        captions = []
        selectedCaption = nil
        subtitleCues = []
        streamError = streams.isEmpty ? "No playable stream URL for this channel" : nil
        streamLoading = false
        miniPlayerMode = false
        resumePositionSeconds = 0
    }

    func openSportsMatch(_ match: SportsMatch) {
        let streams: [StreamOption] = match.streamUrl.hasPrefix("http")
            ? [StreamOption(id: "sport_\(match.id)", label: "Live Stream", quality: "HD", url: match.streamUrl, format: "HLS", headers: ["User-Agent": MovieBoxDirectClient.chromeUserAgent])]
            : []
        let item = MediaItem(
            id: match.id,
            title: "\(match.homeTeam) vs \(match.awayTeam)",
            posterUrl: match.homeLogo,
            backdropUrl: match.awayLogo,
            mediaType: .movie,
            source: "sports",
            languageBadge: match.league
        )
        selectedMedia = item
        mediaDetail = MediaDetail(item: item, synopsis: "\(match.league) • \(match.statusText) • \(match.scoreText)", streams: streams)
        detailLoading = false
        isMovie = true
        self.streams = streams
        selectedStream = streams.first
        failedStreamUrls = []
        captions = []
        selectedCaption = nil
        subtitleCues = []
        streamError = streams.isEmpty ? "Live stream URL not published yet" : nil
        streamLoading = false
        miniPlayerMode = false
        resumePositionSeconds = 0
    }

    func openMediaDetail(_ item: MediaItem, season: Int = 1, episode: Int = 1, resumeSeconds: Double = 0) {
        activeTvChannel = nil
        selectedMedia = item
        mediaDetail = nil
        detailLoading = true
        isMovie = item.mediaType == .movie
        selectedSeason = max(1, season)
        selectedEpisode = max(1, episode)
        streams = []
        selectedStream = nil
        failedStreamUrls = []
        captions = []
        selectedCaption = nil
        subtitleCues = []
        streamError = nil
        streamLoading = true
        resumePositionSeconds = resumeSeconds
        miniPlayerMode = false

        Task {
            let detail: MediaDetail
            if item.source == Server2Client.source {
                detail = (await s2.mediaDetail(item: item)) ?? MediaDetail(item: item)
            } else {
                detail = await direct.getDetails(item: item, lang: selectedLanguage.rawValue, safeMode: safeMode)
            }
            mediaDetail = detail
            detailLoading = false
            let hasSeasons = !detail.seasons.isEmpty
            isMovie = !hasSeasons && detail.item.mediaType == .movie
            if let firstSe = detail.seasons.first {
                if !detail.seasons.contains(where: { $0.seasonNumber == selectedSeason }) {
                    selectedSeason = firstSe.seasonNumber
                    selectedEpisode = firstSe.episodes.first?.episode ?? 1
                }
            }
            await resolveStreams(for: detail.item, isMovie: isMovie, se: selectedSeason, ep: selectedEpisode)
        }
    }

    func selectEpisode(season: Int, episode: Int) {
        selectedSeason = season
        selectedEpisode = episode
        resumePositionSeconds = 0
        guard let item = mediaDetail?.item ?? selectedMedia else { return }
        Task {
            await resolveStreams(for: item, isMovie: false, se: season, ep: episode)
        }
    }

    func resolveStreams(for item: MediaItem, isMovie: Bool, se: Int, ep: Int) async {
        streamLoading = true
        streamError = nil
        failedStreamUrls = []

        if item.source == Server2Client.source {
            let s2Streams = await s2.streams(item: item, season: isMovie ? 0 : se, episode: isMovie ? 0 : ep)
            streams = s2Streams
            selectedStream = s2Streams.first
            captions = []
            selectedCaption = nil
            subtitleCues = []
            streamLoading = false
            if s2Streams.isEmpty { streamError = "No playable links found for this title." }
            return
        }

        let effectiveSe = isMovie ? 0 : max(1, se)
        let effectiveEp = isMovie ? 0 : max(1, ep)
        let (foundStreams, foundCaptions) = await direct.getStreams(
            subjectId: item.id,
            detailPath: item.detailPath,
            se: effectiveSe,
            ep: effectiveEp,
            lang: selectedLanguage.rawValue
        )
        streams = foundStreams
        selectedStream = foundStreams.first
        captions = foundCaptions
        selectedCaption = foundCaptions.first(where: { $0.language.lowercased().hasPrefix("en") }) ?? foundCaptions.first
        streamLoading = false
        if foundStreams.isEmpty {
            streamError = "Stream links unavailable right now. Tap Retry or try Server 2."
        }
        if let cap = selectedCaption {
            subtitleCues = await SubtitleParser.loadAndParse(urlString: cap.url)
        } else {
            subtitleCues = []
        }
    }

    func selectStream(_ stream: StreamOption) {
        selectedStream = stream
        streamError = nil
    }

    func fallbackNextStream(failedUrl: String) {
        failedStreamUrls.insert(failedUrl)
        if let next = streams.first(where: { !failedStreamUrls.contains($0.url) }) {
            selectedStream = next
            streamError = nil
        } else {
            streamError = "Playback failed on available servers. Tap Retry."
        }
    }

    func selectCaption(_ track: CaptionTrack?) {
        selectedCaption = track
        guard let track else {
            subtitleCues = []
            return
        }
        Task {
            subtitleCues = await SubtitleParser.loadAndParse(urlString: track.url)
        }
    }

    func switchDub(_ dub: DubVersion) {
        guard let cur = mediaDetail?.item ?? selectedMedia else { return }
        var switched = cur
        switched = MediaItem(
            id: dub.subjectId,
            title: cur.title,
            posterUrl: cur.posterUrl,
            backdropUrl: cur.backdropUrl,
            mediaType: cur.mediaType,
            source: cur.source,
            detailPath: dub.detailPath.isEmpty ? cur.detailPath : dub.detailPath
        )
        openMediaDetail(switched, season: selectedSeason, episode: selectedEpisode, resumeSeconds: 0)
    }

    func openStaff(_ member: CastMember) {
        Task {
            activeStaffDetail = await direct.getStaffDetail(member: member, safeMode: safeMode)
        }
    }

    func closeDetail() {
        selectedMedia = nil
        mediaDetail = nil
        streams = []
        selectedStream = nil
        captions = []
        selectedCaption = nil
        subtitleCues = []
        miniPlayerMode = false
        activeTvChannel = nil
    }
}
