import Foundation

enum ContentSource: String, CaseIterable, Codable, Identifiable {
    case all = "all"
    case moviebox = "moviebox"
    case movielinkbd = "movielinkbd"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "All Servers"
        case .moviebox: return "Server 1"
        case .movielinkbd: return "Server 2"
        }
    }
}

enum ContentLanguage: String, CaseIterable, Codable, Identifiable {
    case en = "en"
    case hi = "hi"
    case bn = "bn"
    case ar = "ar"
    case fr = "fr"
    case idLang = "id"
    case ur = "ur"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .en: return "English"
        case .hi: return "Hindi"
        case .bn: return "Bengali"
        case .ar: return "Arabic"
        case .fr: return "French"
        case .idLang: return "Indonesian"
        case .ur: return "Urdu"
        }
    }
}

enum MediaCategoryType: String, Codable {
    case movie = "MOVIE"
    case series = "SERIES"
    case anime = "ANIME"
    case drama = "DRAMA"
    case short = "SHORT"

    var label: String {
        switch self {
        case .movie: return "Movie"
        case .series: return "Series"
        case .anime: return "Anime"
        case .drama: return "Drama"
        case .short: return "Short"
        }
    }

    static func fromRaw(_ raw: String?) -> MediaCategoryType {
        let lower = (raw ?? "").lowercased()
        if lower.contains("anime") { return .anime }
        if lower.contains("drama") || lower.contains("kdrama") || lower.contains("cdrama") { return .drama }
        if lower.contains("short") || lower.contains("reel") { return .short }
        if lower.contains("tv") || lower.contains("series") || lower.contains("season") || lower.contains("show") {
            return .series
        }
        return .movie
    }
}

struct MediaItem: Identifiable, Codable, Hashable {
    let id: String
    var title: String
    var posterUrl: String = ""
    var backdropUrl: String = ""
    var mediaType: MediaCategoryType = .movie
    var source: String = "moviebox"
    var year: String = ""
    var rating: String = ""
    var languageBadge: String = ""
    var qualityBadge: String = ""
    var genres: [String] = []
    var country: String = ""
    var releaseDate: String = ""
    var bookedCount: String = ""
    var rank: Int? = nil
    var detailPath: String = ""
    var description: String = ""
}

struct HomeSection: Identifiable, Hashable {
    let id: String
    let title: String
    let items: [MediaItem]
    var categoryPath: String = ""
    var isRanked: Bool = false
    var isUpcoming: Bool = false
}

struct SportsMatch: Identifiable, Hashable {
    let id: String
    let league: String
    let homeTeam: String
    let awayTeam: String
    var homeLogo: String = ""
    var awayLogo: String = ""
    var scoreText: String = ""
    var statusText: String = ""
    var startTime: String = ""
    var isLive: Bool = false
    var streamUrl: String = ""
}

struct HomeFeed {
    var banners: [MediaItem] = []
    var sections: [HomeSection] = []
    var sportsMatches: [SportsMatch] = []
    var upcomingItems: [MediaItem] = []
    var trendingItems: [MediaItem] = []
}

struct EpisodeInfo: Identifiable, Hashable, Codable {
    var id: String { "\(season)_\(episode)" }
    let season: Int
    let episode: Int
    let title: String
    var thumbnailUrl: String = ""
    var durationText: String = ""
}

struct SeasonInfo: Identifiable, Hashable {
    var id: Int { seasonNumber }
    let seasonNumber: Int
    let title: String
    let episodes: [EpisodeInfo]
}

struct StreamOption: Identifiable, Hashable, Codable {
    let id: String
    let label: String
    let quality: String
    let url: String
    var format: String = ""
    var audioLanguage: String = ""
    var sizeText: String = ""
    var headers: [String: String] = [:]
}

struct CaptionTrack: Identifiable, Hashable, Codable {
    let id: String
    let language: String
    let label: String
    let url: String
}

struct CastMember: Identifiable, Hashable {
    let id: String
    let name: String
    var role: String = ""
    var avatarUrl: String = ""
}

struct StaffDetail {
    let member: CastMember
    var bio: String = ""
    var works: [MediaItem] = []
}

struct DubVersion: Identifiable, Hashable {
    var id: String { subjectId }
    let subjectId: String
    var detailPath: String = ""
    let label: String
}

struct MediaDetail {
    var item: MediaItem
    var synopsis: String = ""
    var durationText: String = ""
    var seasonCount: Int = 0
    var seasons: [SeasonInfo] = []
    var cast: [CastMember] = []
    var audioLanguages: [String] = []
    var dubVersions: [DubVersion] = []
    var streams: [StreamOption] = []
    var captions: [CaptionTrack] = []
    var related: [MediaItem] = []
}

struct ReelItem: Identifiable, Hashable {
    let id: String
    let title: String
    var description: String = ""
    let videoUrl: String
    var posterUrl: String = ""
    var subjectId: String = ""
    var source: String = "moviebox"
    var category: String = "Reel"
    var durationText: String = ""
}

struct CategoryChip: Identifiable, Hashable {
    let id: String
    let name: String
    let path: String
    var group: String = "Collections"
    var imageUrl: String = ""
}

struct FilterOptions {
    var genres: [String] = ["Action", "Drama", "Anime", "Sci-Fi", "Thriller", "Comedy", "Romance", "Horror", "Fantasy"]
    var years: [String] = ["2026", "2025", "2024", "2023", "2022", "2021", "2020"]
    var categories: [(String, String)] = [
        ("movies", "Movies"),
        ("tv", "TV Series"),
        ("anime", "Anime"),
        ("drama", "Dramas")
    ]
    var platforms: [(String, String)] = [
        ("Netflix", "Netflix"),
        ("Hoichoi", "Hoichoi"),
        ("PrimeVideo", "Prime Video"),
        ("Zee5", "ZEE5"),
        ("Disney", "Disney+"),
        ("AppleTV", "Apple TV+"),
        ("Viu", "Viu"),
        ("Hulu", "Hulu"),
        ("chorki", "Chorki"),
        ("Showmax", "Showmax")
    ]
}

struct TvSource: Hashable, Codable {
    let url: String
    let quality: String
    let userAgent: String
    var referer: String = ""
}

struct TvChannel: Identifiable, Hashable {
    let id: String
    let name: String
    let group: String
    var logo: String
    let sources: [TvSource]
    var tvgId: String = ""
    var tags: Set<String> = []
}

struct WatchHistoryEntry: Identifiable, Codable, Hashable {
    let id: String
    let item: MediaItem
    var season: Int = 1
    var episode: Int = 1
    var positionSeconds: Double = 0
    var durationSeconds: Double = 0
    var updatedAt: Date = Date()
}

struct DownloadedVideo: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let posterUrl: String
    let quality: String
    let localFileName: String
    let fileSizeBytes: Int64
    let downloadedAt: Date
    var season: Int?
    var episode: Int?
}

struct ActiveDownloadTask: Identifiable {
    let id: String
    let title: String
    let posterUrl: String
    let quality: String
    var progress: Double
    var receivedBytes: Int64
    var totalBytes: Int64
}

struct ApiStatusInfo {
    let isOnline: Bool
    let statusText: String
    var version: String = ""
    var latencyMs: Int = 0
}

struct FeedbackItem: Identifiable {
    let id: String
    let category: String
    let message: String
    let status: String
    let reply: String
    let createdAt: String
    let fixedAt: String
    var isFixed: Bool { status == "fixed" }
}

struct InboxItem: Identifiable, Hashable {
    var id: String { "\(title)_\(at)" }
    let title: String
    let body: String
    let image: String
    let link: String
    let at: TimeInterval
}

struct PopupConfig {
    let enabled: Bool
    let id: String
    let title: String
    let message: String
    let buttonText: String
    let buttonUrl: String
    let perks: [String]
    let price: String
    let showEveryHours: Int
    let image: String
    let backdrop: String
}

struct ConsoleConfig {
    var premium: PopupConfig?
    var announcement: PopupConfig?
    var maintenanceOn: Bool = false
    var maintenanceMessage: String = ""
    var server2Url: String = ""
    var tvPlaylistUrl: String = ""
}
