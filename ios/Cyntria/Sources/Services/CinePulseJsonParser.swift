import Foundation

enum CinePulseJsonParser {
    private static let matureKeywords: [String] = [
        "adult18plus", "18+", "(18)", "[18]", "hentai", "uncensored", "midnight", "erotic", "erotica",
        "porn", "xxx", "nsfw", "ecchi", "taboo charming", "bible black", "inbo", "overflow",
        "seduction", "seductive", "sensual", "nude", "naked", "nudity", "uncut", "unrated",
        "softcore", "hardcore", "lust", "hot web series", "bold web series", "adult web",
        "ullu", "kooku", "primeflix", "hotshots", "hotshot", "fliz", "rabbit movies", "hunters app",
        "besharams", "cineprime", "nuefliks", "voovi", "tadka prime", "triflicks", "atrangii",
        "bigshots", "hotx", "neonx", "mood x", "moodx", "jalva", "yessma", "kangan app",
        "18 plus", "adults only", "for adults"
    ]

    private static let matureWordsRegex = try? NSRegularExpression(
        pattern: "\\b(sex|sexy|sexual|adult|adults|bdsm|fetish|milf|nsfw|jav|av idol|r18|r-18|xxx)\\b",
        options: [.caseInsensitive]
    )

    static func isSafeText(_ text: String) -> Bool {
        let lower = text.lowercased()
        if matureKeywords.contains(where: { lower.contains($0) }) { return false }
        if let regex = matureWordsRegex {
            let range = NSRange(lower.startIndex..., in: lower)
            if regex.firstMatch(in: lower, options: [], range: range) != nil {
                return false
            }
        }
        return true
    }

    static func firstNonBlank(_ dict: [String: Any], _ keys: String...) -> String {
        for key in keys {
            guard let raw = dict[key] else { continue }
            if let s = raw as? String {
                let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty && trimmed.lowercased() != "null" { return trimmed }
            } else if let n = raw as? NSNumber {
                return n.stringValue
            }
        }
        return ""
    }

    static func intValue(_ dict: [String: Any], _ keys: String...) -> Int? {
        for key in keys {
            guard let raw = dict[key] else { continue }
            if let i = raw as? Int { return i }
            if let n = raw as? NSNumber { return n.intValue }
            if let s = raw as? String, let i = Int(s.trimmingCharacters(in: .whitespacesAndNewlines)) { return i }
        }
        return nil
    }

    static func extractImageUrl(_ dict: [String: Any], _ keys: String...) -> String {
        for key in keys {
            guard let raw = dict[key] else { continue }
            if let s = raw as? String, s.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("http") {
                return s.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if let nested = raw as? [String: Any] {
                let u = firstNonBlank(nested, "url", "src", "image", "cover", "poster", "thumbnail", "high", "original")
                if u.hasPrefix("http") { return u }
            }
        }
        return ""
    }

    static func jsonObject(from data: Data) -> [String: Any]? {
        try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
    }

    static func jsonAny(from data: Data) -> Any? {
        try? JSONSerialization.jsonObject(with: data, options: [])
    }

    private static func unwrapRoot(_ data: Data) -> Any? {
        guard let root = jsonAny(from: data) else { return nil }
        if let arr = root as? [Any] { return arr }
        if let obj = root as? [String: Any] {
            return obj["data"] ?? obj["result"] ?? obj["results"] ?? obj
        }
        return nil
    }

    static func parseMediaItem(_ obj: [String: Any], defaultSource: String = "moviebox") -> MediaItem? {
        let title = firstNonBlank(obj, "title", "name", "subjectTitle", "movieTitle", "label")
        if title.isEmpty { return nil }

        let id = firstNonBlank(obj, "subjectId", "id", "movieId", "slug", "detailPath", "url")
        let finalId = id.isEmpty ? title : id

        let poster = extractImageUrl(obj, "poster", "posterUrl", "cover", "coverUrl", "thumbnail", "thumb", "image", "img", "verticalCover", "pic")
        var backdrop = extractImageUrl(obj, "backdrop", "backdropUrl", "banner", "bannerUrl", "horizontalCover", "still", "cover")
        if backdrop.isEmpty { backdrop = poster }

        let src = firstNonBlank(obj, "source", "provider", "site")
        let finalSource = src.isEmpty ? defaultSource : src

        let rawType = firstNonBlank(obj, "subjectType", "type", "mediaType", "category", "contentType")
        let type: MediaCategoryType
        switch rawType {
        case "1": type = .movie
        case "2": type = .series
        case "6": type = .short
        default:
            let fallback = rawType.isEmpty ? firstNonBlank(obj, "genre", "genres") : rawType
            type = MediaCategoryType.fromRaw(fallback)
        }

        let ratingRaw = firstNonBlank(obj, "imdbRatingValue", "rating", "score", "imdb", "voteAverage")
        let rating = (ratingRaw == "0" || ratingRaw == "0.0") ? "" : String(ratingRaw.prefix(5))

        let releaseDate = firstNonBlank(obj, "releaseDate", "release_date", "airDate", "date")
        var year = firstNonBlank(obj, "year", "releaseYear")
        if year.isEmpty && releaseDate.count >= 4 {
            let prefix4 = String(releaseDate.prefix(4))
            if prefix4.allSatisfy({ $0.isNumber }) { year = prefix4 }
        }

        var languageBadge = firstNonBlank(obj, "dubs", "language", "lang", "audio", "subtitles", "badge", "corner")
        if languageBadge.isEmpty {
            let regex = try? NSRegularExpression(pattern: "\\[(Hindi|Bengali|English|Dual Audio|Sub|Dub|Tamil|Telugu|Punjabi)\\]", options: [.caseInsensitive])
            let range = NSRange(title.startIndex..., in: title)
            if let match = regex?.firstMatch(in: title, options: [], range: range),
               let r = Range(match.range(at: 1), in: title) {
                languageBadge = String(title[r])
            }
        }
        languageBadge = String(languageBadge.prefix(28))

        let qualityBadge = String(firstNonBlank(obj, "quality", "resolution", "hd", "tag").prefix(16))
        let detailPath = firstNonBlank(obj, "detailPath", "url", "link", "slug")
        let description = firstNonBlank(obj, "description", "overview", "synopsis", "plot", "intro")
        let country = firstNonBlank(obj, "countryName", "country", "region")
        let booked = firstNonBlank(obj, "bookedCount", "bookings", "appointments")

        var genres: [String] = []
        let genresRaw = obj["genres"] ?? obj["genre"] ?? obj["tags"]
        if let arr = genresRaw as? [Any] {
            for elem in arr {
                if let s = elem as? String {
                    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !t.isEmpty { genres.append(t) }
                } else if let gObj = elem as? [String: Any] {
                    let g = firstNonBlank(gObj, "name", "title", "label")
                    if !g.isEmpty { genres.append(g) }
                }
            }
        } else if let s = genresRaw as? String {
            let parts = s.components(separatedBy: CharacterSet(charactersIn: ",/|"))
            genres = parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        }

        let rankVal = intValue(obj, "rank", "ranking").flatMap { $0 > 0 ? $0 : nil }

        return MediaItem(
            id: finalId,
            title: title,
            posterUrl: poster,
            backdropUrl: backdrop,
            mediaType: type,
            source: finalSource,
            year: year,
            rating: rating,
            languageBadge: languageBadge,
            qualityBadge: qualityBadge,
            genres: genres,
            country: country,
            releaseDate: releaseDate,
            bookedCount: booked,
            rank: rankVal,
            detailPath: detailPath,
            description: description
        )
    }

    static func parseMediaList(_ data: Data, safeMode: Bool, defaultSource: String = "moviebox") -> [MediaItem] {
        var result: [MediaItem] = []
        var seen = Set<String>()

        func collectFromArray(_ arr: [[String: Any]], sourceHint: String) {
            for obj in arr {
                let nested = (obj["subject"] as? [String: Any]) ?? (obj["item"] as? [String: Any]) ?? obj
                guard let item = parseMediaItem(nested, defaultSource: sourceHint) else { continue }
                if safeMode && (!isSafeText(item.title) || !isSafeText(item.detailPath) || !isSafeText(item.genres.joined(separator: " "))) {
                    continue
                }
                let key = "\(item.source):\(item.id.lowercased()):\(item.title.lowercased())"
                if seen.insert(key).inserted {
                    result.append(item)
                }
            }
        }

        func walk(_ node: Any?, sourceHint: String, depth: Int) {
            guard let node, depth <= 5 else { return }
            if let arr = node as? [[String: Any]] {
                collectFromArray(arr, sourceHint: sourceHint)
            } else if let dict = node as? [String: Any] {
                let listKeys = ["subjectList", "items", "subjects", "results", "list", "movies", "series", "data", "records", "catalog"]
                for k in listKeys {
                    if let arr = dict[k] as? [[String: Any]], !arr.isEmpty {
                        collectFromArray(arr, sourceHint: sourceHint)
                    }
                }
                if let months = dict["monthList"] as? [[String: Any]] {
                    for m in months {
                        if let subj = m["subjects"] as? [[String: Any]] {
                            collectFromArray(subj, sourceHint: sourceHint)
                        }
                    }
                }
                for (key, nextSrc) in [("moviebox", "moviebox"), ("movielinkbd", "movielinkbd"), ("sources", sourceHint), ("data", sourceHint)] {
                    if let child = dict[key], child is [String: Any] || child is [Any] {
                        walk(child, sourceHint: nextSrc, depth: depth + 1)
                    }
                }
            }
        }

        if let root = jsonObject(from: data) {
            walk(root, sourceHint: defaultSource, depth: 0)
        } else if let arr = jsonAny(from: data) as? [[String: Any]] {
            collectFromArray(arr, sourceHint: defaultSource)
        }
        return result
    }

    static func parseHomeFeed(_ data: Data, safeMode: Bool) -> HomeFeed {
        var banners: [MediaItem] = []
        var sections: [HomeSection] = []
        var sports: [SportsMatch] = []
        var seenSections = Set<String>()

        func cleanBrandTitle(_ s: String) -> String {
            var out = s
            out = out.replacingOccurrences(of: "movie link bd", with: "Cyntria", options: .caseInsensitive)
            out = out.replacingOccurrences(of: "movielinkbd", with: "Cyntria", options: .caseInsensitive)
            out = out.replacingOccurrences(of: "movie box", with: "Cyntria", options: .caseInsensitive)
            out = out.replacingOccurrences(of: "moviebox", with: "Cyntria", options: .caseInsensitive)
            return out
        }

        func addSection(title: String, rawItems: [[String: Any]]?, sourceHint: String, categoryPath: String = "") {
            guard let rawItems, !rawItems.isEmpty else { return }
            if safeMode && (!isSafeText(title) || !isSafeText(categoryPath)) { return }
            var parsed: [MediaItem] = []
            for obj in rawItems {
                let target = (obj["subject"] as? [String: Any]) ?? obj
                guard let item = parseMediaItem(target, defaultSource: sourceHint) else { continue }
                if safeMode && (!isSafeText(item.title) || !isSafeText(item.detailPath)) { continue }
                parsed.append(item)
            }
            guard !parsed.isEmpty else { return }
            let rawTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanTitle = rawTitle.isEmpty ? "Featured" : rawTitle
            let dedupKey = "\(sourceHint.lowercased()):\(cleanTitle.lowercased())"
            if seenSections.insert(dedupKey).inserted {
                let lower = cleanTitle.lowercased()
                sections.append(
                    HomeSection(
                        id: dedupKey,
                        title: cleanBrandTitle(cleanTitle),
                        items: parsed,
                        categoryPath: categoryPath,
                        isRanked: lower.contains("top") || lower.contains("trending") || lower.contains("rank"),
                        isUpcoming: lower.contains("coming") || lower.contains("upcoming")
                    )
                )
            }
        }

        func extractFromBlock(_ block: [String: Any], sourceHint: String) {
            for key in ["banners", "banner", "hero", "featured", "slider", "carousel"] {
                let node = block[key]
                let arr: [[String: Any]]? = (node as? [[String: Any]])
                    ?? ((node as? [String: Any])?["items"] as? [[String: Any]])
                    ?? ((node as? [String: Any])?["list"] as? [[String: Any]])
                if let arr {
                    for obj in arr {
                        let target = (obj["subject"] as? [String: Any]) ?? obj
                        guard var item = parseMediaItem(target, defaultSource: sourceHint) else { continue }
                        let bannerImg = extractImageUrl(obj, "image", "banner", "backdrop", "cover", "poster")
                        if !bannerImg.isEmpty { item.backdropUrl = bannerImg }
                        if item.posterUrl.isEmpty { item.posterUrl = item.backdropUrl }
                        if !safeMode || isSafeText(item.title) {
                            banners.append(item)
                        }
                    }
                }
            }

            for key in ["operatingList", "sections", "rows", "shelves", "categories", "blocks", "lists"] {
                guard let arr = block[key] as? [[String: Any]] else { continue }
                for sec in arr {
                    let secType = firstNonBlank(sec, "type").uppercased()
                    let secTitle = firstNonBlank(sec, "title", "name", "heading", "label")
                    let catPath = firstNonBlank(sec, "path", "category", "url", "moreUrl")

                    if secType == "BANNER" {
                        let bObj = sec["banner"] as? [String: Any]
                        let bItems = (bObj?["items"] as? [[String: Any]]) ?? (sec["items"] as? [[String: Any]]) ?? []
                        for bo in bItems {
                            let subj = (bo["subject"] as? [String: Any]) ?? bo
                            guard var item = parseMediaItem(subj, defaultSource: sourceHint) else { continue }
                            let img = extractImageUrl(bo, "image", "cover", "banner")
                            if !img.isEmpty { item.backdropUrl = img }
                            if item.posterUrl.isEmpty { item.posterUrl = item.backdropUrl }
                            if !safeMode || isSafeText(item.title) { banners.append(item) }
                        }
                        continue
                    }

                    if secType == "SPORT_LIVE" || secType == "LIVE" {
                        let liveArr = (sec["liveList"] as? [[String: Any]])
                            ?? (sec["matches"] as? [[String: Any]])
                            ?? (sec["items"] as? [[String: Any]])
                        if let liveArr { sports.append(contentsOf: parseSportsArray(liveArr)) }
                        continue
                    }

                    let itemsArr = (sec["subjects"] as? [[String: Any]])
                        ?? (sec["items"] as? [[String: Any]])
                        ?? (sec["list"] as? [[String: Any]])
                        ?? (sec["movies"] as? [[String: Any]])
                        ?? (sec["data"] as? [[String: Any]])
                    addSection(title: secTitle, rawItems: itemsArr, sourceHint: sourceHint, categoryPath: catPath)
                }
            }

            let directRows: [(String, String)] = [
                ("trending", "Trending Now"),
                ("trendingMovies", "Trending Movies"),
                ("trendingSeries", "Trending Series"),
                ("popular", "Popular Picks"),
                ("latest", "Latest Releases"),
                ("recent", "Recently Added"),
                ("anime", "Top Anime"),
                ("dramas", "Asian Dramas"),
                ("movies", "Featured Movies"),
                ("series", "TV Series"),
                ("items", sourceHint == "movielinkbd" ? "Server 2 Picks" : "Featured Picks")
            ]
            for (k, fallbackTitle) in directRows {
                if let arr = block[k] as? [[String: Any]], !arr.isEmpty {
                    addSection(title: fallbackTitle, rawItems: arr, sourceHint: sourceHint)
                }
            }
        }

        guard let root = jsonObject(from: data) else { return HomeFeed() }
        let dataNode = (root["data"] as? [String: Any]) ?? root
        extractFromBlock(dataNode, sourceHint: "moviebox")
        for (key, src) in [("moviebox", "moviebox"), ("movielinkbd", "movielinkbd")] {
            if let sub = (dataNode[key] as? [String: Any]) ?? (root[key] as? [String: Any]) {
                extractFromBlock(sub, sourceHint: src)
            }
        }

        var seenBanners = Set<String>()
        let dedupBanners = banners.filter { seenBanners.insert($0.title.lowercased()).inserted }
        let finalBanners = dedupBanners.isEmpty
            ? Array((sections.first?.items ?? []).prefix(6))
            : Array(dedupBanners.prefix(8))

        var seenSports = Set<String>()
        let uniqueSports = sports.filter { seenSports.insert($0.id).inserted }
        return HomeFeed(banners: finalBanners, sections: sections, sportsMatches: uniqueSports)
    }

    static func parseSportsMatches(_ data: Data) -> [SportsMatch] {
        guard let root = unwrapRoot(data) else { return [] }
        if let arr = root as? [[String: Any]] { return parseSportsArray(arr) }
        if let obj = root as? [String: Any] {
            let arr = (obj["matches"] as? [[String: Any]])
                ?? (obj["liveList"] as? [[String: Any]])
                ?? (obj["items"] as? [[String: Any]])
                ?? (obj["list"] as? [[String: Any]])
                ?? (obj["data"] as? [[String: Any]])
            if let arr { return parseSportsArray(arr) }
        }
        return []
    }

    private static func findStreamUrl(_ node: Any?, depth: Int) -> String {
        guard depth <= 5, let node else { return "" }
        if let dict = node as? [String: Any] {
            let ordered = dict.keys.sorted { a, b in
                let keywords = ["m3u8", "hls", "stream", "live", "play", "source", "url", "link"]
                let ac = keywords.filter { a.lowercased().contains($0) }.count
                let bc = keywords.filter { b.lowercased().contains($0) }.count
                return ac > bc
            }
            for k in ordered {
                if let v = dict[k] as? String, v.hasPrefix("http") {
                    let l = v.lowercased()
                    let kl = k.lowercased()
                    let looksLikeVideo = l.contains(".m3u8") || l.contains(".flv") || l.contains(".mp4") || l.contains("/hls") || l.contains("/live")
                    let keySaysStream = ["stream", "play", "live", "hls", "m3u8"].contains { kl.contains($0) }
                    if looksLikeVideo || (keySaysStream && !(l.contains(".png") || l.contains(".jpg") || l.contains(".webp"))) {
                        return v
                    }
                }
            }
            for k in ordered {
                let found = findStreamUrl(dict[k], depth: depth + 1)
                if !found.isEmpty { return found }
            }
        } else if let arr = node as? [Any] {
            for elem in arr {
                let found = findStreamUrl(elem, depth: depth + 1)
                if !found.isEmpty { return found }
            }
        }
        return ""
    }

    private static func parseSportsArray(_ arr: [[String: Any]]) -> [SportsMatch] {
        var out: [SportsMatch] = []
        for (i, obj) in arr.enumerated() {
            let t1 = (obj["team1"] as? [String: Any]) ?? (obj["homeTeam"] as? [String: Any]) ?? (obj["home"] as? [String: Any])
            let t2 = (obj["team2"] as? [String: Any]) ?? (obj["awayTeam"] as? [String: Any]) ?? (obj["away"] as? [String: Any])
            let homeName = t1.map { firstNonBlank($0, "name", "title", "shortName") }.flatMap { $0.isEmpty ? nil : $0 }
                ?? firstNonBlank(obj, "homeTeamName", "team1Name", "home", "title")
            let awayName = t2.map { firstNonBlank($0, "name", "title", "shortName") }.flatMap { $0.isEmpty ? nil : $0 }
                ?? firstNonBlank(obj, "awayTeamName", "team2Name", "away")
            if homeName.isEmpty && awayName.isEmpty { continue }

            let s1 = t1.map { firstNonBlank($0, "score") }.flatMap { $0.isEmpty ? nil : $0 } ?? firstNonBlank(obj, "homeScore", "score1")
            let s2 = t2.map { firstNonBlank($0, "score") }.flatMap { $0.isEmpty ? nil : $0 } ?? firstNonBlank(obj, "awayScore", "score2")
            var scoreText = firstNonBlank(obj, "score")
            if scoreText.isEmpty {
                scoreText = (!s1.isEmpty || !s2.isEmpty) ? "\(s1.isEmpty ? "0" : s1) - \(s2.isEmpty ? "0" : s2)" : "VS"
            }

            let status = firstNonBlank(obj, "statusText", "status", "matchStatus", "state")
            let isLive = (obj["isLive"] as? Bool ?? false)
                || status.localizedCaseInsensitiveContains("live")
                || status.localizedCaseInsensitiveContains("playing")

            let directUrl = firstNonBlank(obj, "streamUrl", "url", "playUrl", "liveUrl", "hlsUrl", "m3u8", "playPath")
            let streamUrl = directUrl.hasPrefix("http") ? directUrl : findStreamUrl(obj, depth: 0)

            let id = firstNonBlank(obj, "id", "matchId")
            let league = firstNonBlank(obj, "league", "leagueName", "tournament", "competition")

            out.append(
                SportsMatch(
                    id: id.isEmpty ? "\(homeName)_\(awayName)_\(i)" : id,
                    league: league.isEmpty ? "Live Sports" : league,
                    homeTeam: homeName.isEmpty ? "Home" : homeName,
                    awayTeam: awayName.isEmpty ? "Away" : awayName,
                    homeLogo: t1.map { extractImageUrl($0, "logo", "avatar", "icon", "image") } ?? "",
                    awayLogo: t2.map { extractImageUrl($0, "logo", "avatar", "icon", "image") } ?? "",
                    scoreText: scoreText,
                    statusText: status.isEmpty ? (isLive ? "LIVE" : "Upcoming") : status,
                    startTime: firstNonBlank(obj, "startTime", "time", "kickoff", "date"),
                    isLive: isLive,
                    streamUrl: streamUrl
                )
            )
        }
        return out
    }

    static func parseDirectReels(_ data: Data, safeMode: Bool) -> [ReelItem] {
        var list: [ReelItem] = []
        var seen = Set<String>()
        guard let root = jsonObject(from: data) else { return [] }
        let dataNode = (root["data"] as? [String: Any]) ?? root

        for key in ["subjectList", "items", "subjects", "list", "results"] {
            guard let arr = dataNode[key] as? [[String: Any]] else { continue }
            for (i, raw) in arr.enumerated() {
                let obj = (raw["subject"] as? [String: Any]) ?? raw
                let title = firstNonBlank(obj, "title", "name", "subjectTitle")
                if title.isEmpty { continue }
                if safeMode && !isSafeText(title) { continue }

                let trailerObj = obj["trailer"] as? [String: Any]
                let videoAddr = trailerObj?["videoAddress"] as? [String: Any]
                var videoUrl = videoAddr.map { firstNonBlank($0, "url", "playUrl", "mp4") } ?? ""
                if videoUrl.isEmpty, let trailerObj {
                    videoUrl = firstNonBlank(trailerObj, "url", "videoUrl", "playUrl")
                }
                if !videoUrl.hasPrefix("http") || !seen.insert(videoUrl).inserted { continue }

                let poster = extractImageUrl(obj, "cover", "poster", "posterUrl", "verticalCover", "thumbnail", "image")
                let subjectId = firstNonBlank(obj, "subjectId", "id")
                let durSec = videoAddr.flatMap { intValue($0, "duration") } ?? 0
                let durText = durSec > 0 ? String(format: "%d:%02d", durSec / 60, durSec % 60) : ""
                let genre = firstNonBlank(obj, "genre").components(separatedBy: ",").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

                list.append(
                    ReelItem(
                        id: subjectId.isEmpty ? "mb_reel_\(i)" : subjectId,
                        title: title,
                        description: firstNonBlank(obj, "description", "overview", "intro"),
                        videoUrl: videoUrl,
                        posterUrl: poster,
                        subjectId: subjectId,
                        source: "moviebox",
                        category: genre.isEmpty ? "Trailer Reel" : genre,
                        durationText: durText
                    )
                )
            }
        }
        return list
    }

    static func parseSuggestions(_ data: Data, safeMode: Bool) -> [String] {
        var out: [String] = []
        guard let root = unwrapRoot(data) else { return [] }

        func extract(_ arr: [Any]) {
            for elem in arr {
                let text: String
                if let s = elem as? String {
                    text = s.trimmingCharacters(in: .whitespacesAndNewlines)
                } else if let obj = elem as? [String: Any] {
                    text = firstNonBlank(obj, "title", "keyword", "word", "name", "query", "text")
                } else {
                    text = ""
                }
                if !text.isEmpty && (!safeMode || isSafeText(text)) {
                    out.append(text)
                }
            }
        }

        if let arr = root as? [Any] {
            extract(arr)
        } else if let obj = root as? [String: Any] {
            for k in ["everyoneSearch", "suggestions", "items", "list", "keywords", "hotSearch", "results", "data", "moviebox", "movielinkbd"] {
                if let arr = obj[k] as? [Any] { extract(arr) }
                else if let sub = obj[k] as? [String: Any], let arr = sub["items"] as? [Any] { extract(arr) }
            }
        }
        var seen = Set<String>()
        return Array(out.filter { seen.insert($0).inserted }.prefix(15))
    }

    static func parseFilterOptions(_ data: Data, safeMode: Bool) -> FilterOptions {
        var defaults = FilterOptions()
        guard let root = unwrapRoot(data) as? [String: Any] else { return defaults }

        func stringList(_ keys: String...) -> [String] {
            for k in keys {
                guard let arr = root[k] as? [Any] else { continue }
                var items: [String] = []
                for elem in arr {
                    let s: String
                    if let str = elem as? String { s = str.trimmingCharacters(in: .whitespacesAndNewlines) }
                    else if let obj = elem as? [String: Any] { s = firstNonBlank(obj, "name", "label", "title", "value") }
                    else { s = "" }
                    if !s.isEmpty && (!safeMode || isSafeText(s)) { items.append(s) }
                }
                if !items.isEmpty {
                    var seen = Set<String>()
                    return items.filter { seen.insert($0).inserted }
                }
            }
            return []
        }

        let genres = stringList("genres", "genre")
        let years = stringList("years", "year")
        if !genres.isEmpty { defaults.genres = genres }
        if !years.isEmpty { defaults.years = years }
        return defaults
    }

    static func parseMediaDetail(_ data: Data, fallbackItem: MediaItem) -> MediaDetail {
        guard let rootObj = jsonObject(from: data) else { return MediaDetail(item: fallbackItem) }
        let dataNode = (rootObj["data"] as? [String: Any]) ?? rootObj
        let subject = (dataNode["subject"] as? [String: Any])
            ?? (dataNode["movie"] as? [String: Any])
            ?? (dataNode["details"] as? [String: Any])
            ?? dataNode

        var parsedItem = parseMediaItem(subject, defaultSource: fallbackItem.source) ?? fallbackItem
        if parsedItem.id.isEmpty { parsedItem = MediaItem(id: fallbackItem.id, title: parsedItem.title) }
        if parsedItem.title.isEmpty { parsedItem.title = fallbackItem.title }
        if parsedItem.posterUrl.isEmpty { parsedItem.posterUrl = fallbackItem.posterUrl }
        if parsedItem.backdropUrl.isEmpty {
            parsedItem.backdropUrl = fallbackItem.backdropUrl.isEmpty ? parsedItem.posterUrl : fallbackItem.backdropUrl
        }
        if parsedItem.rating.isEmpty { parsedItem.rating = fallbackItem.rating }
        if parsedItem.year.isEmpty { parsedItem.year = fallbackItem.year }
        if parsedItem.languageBadge.isEmpty { parsedItem.languageBadge = fallbackItem.languageBadge }

        var synopsis = firstNonBlank(subject, "description", "overview", "synopsis", "plot", "intro")
        if synopsis.isEmpty { synopsis = firstNonBlank(dataNode, "description", "overview", "synopsis") }
        if synopsis.isEmpty { synopsis = fallbackItem.description }

        let durSec = intValue(subject, "duration") ?? 0
        var durText = firstNonBlank(subject, "durationText", "runtime")
        if durText.isEmpty && durSec > 60 { durText = "\(durSec / 60) min" }

        var seasons: [SeasonInfo] = []
        let resourceObj = (dataNode["resource"] as? [String: Any]) ?? (subject["resource"] as? [String: Any])
        let seasonsArr = (resourceObj?["seasons"] as? [[String: Any]])
            ?? (dataNode["seasons"] as? [[String: Any]])
            ?? (subject["seasons"] as? [[String: Any]])
            ?? (dataNode["episodesBySeason"] as? [[String: Any]])

        if let seasonsArr {
            for (i, sObj) in seasonsArr.enumerated() {
                let rawSe = intValue(sObj, "se", "season", "seasonNumber") ?? (i + 1)
                let maxEp = intValue(sObj, "maxEp", "episodeCount", "totalEpisodes") ?? 0
                if rawSe == 0 && maxEp <= 0 { continue }
                let seNum = max(1, rawSe)
                let epArr = (sObj["episodes"] as? [Any]) ?? (sObj["list"] as? [Any])
                var episodes: [EpisodeInfo] = []
                if let epArr, !epArr.isEmpty {
                    for (j, elem) in epArr.enumerated() {
                        if let eObj = elem as? [String: Any] {
                            let epNum = intValue(eObj, "ep", "episode", "number") ?? (j + 1)
                            let t = firstNonBlank(eObj, "title", "name")
                            episodes.append(EpisodeInfo(
                                season: seNum,
                                episode: epNum,
                                title: t.isEmpty ? "Episode \(epNum)" : t,
                                thumbnailUrl: extractImageUrl(eObj, "thumbnail", "still", "image", "cover"),
                                durationText: firstNonBlank(eObj, "duration", "runtime")
                            ))
                        } else if let epNum = elem as? Int {
                            episodes.append(EpisodeInfo(season: seNum, episode: epNum, title: "Episode \(epNum)"))
                        }
                    }
                } else if maxEp > 0 {
                    for epNum in 1...min(maxEp, 200) {
                        episodes.append(EpisodeInfo(season: seNum, episode: epNum, title: "Episode \(epNum)"))
                    }
                }
                if !episodes.isEmpty {
                    let sTitle = firstNonBlank(sObj, "title", "name")
                    seasons.append(SeasonInfo(
                        seasonNumber: seNum,
                        title: sTitle.isEmpty ? "Season \(seNum)" : sTitle,
                        episodes: episodes
                    ))
                }
            }
        }

        if seasons.isEmpty, let flatEps = (dataNode["episodes"] as? [[String: Any]]) ?? (subject["episodes"] as? [[String: Any]]), !flatEps.isEmpty {
            let eps: [EpisodeInfo] = flatEps.enumerated().map { idx, eObj in
                let epNum = intValue(eObj, "ep", "episode") ?? (idx + 1)
                let seNum = intValue(eObj, "se", "season") ?? 1
                let t = firstNonBlank(eObj, "title", "name")
                return EpisodeInfo(
                    season: seNum,
                    episode: epNum,
                    title: t.isEmpty ? "Episode \(epNum)" : t,
                    thumbnailUrl: extractImageUrl(eObj, "thumbnail", "still", "image")
                )
            }
            let grouped = Dictionary(grouping: eps, by: { $0.season })
            seasons = grouped.keys.sorted().map { se in
                SeasonInfo(seasonNumber: se, title: "Season \(se)", episodes: grouped[se] ?? [])
            }
        }

        var cast: [CastMember] = []
        if let castArr = (dataNode["stars"] as? [[String: Any]])
            ?? (dataNode["cast"] as? [[String: Any]])
            ?? (subject["stars"] as? [[String: Any]])
            ?? (subject["cast"] as? [[String: Any]]) {
            for (i, cObj) in castArr.enumerated() {
                let name = firstNonBlank(cObj, "name", "title")
                if name.isEmpty { continue }
                let cid = firstNonBlank(cObj, "staffId", "id")
                cast.append(CastMember(
                    id: cid.isEmpty ? "cast_\(i)" : cid,
                    name: name,
                    role: firstNonBlank(cObj, "character", "role", "job"),
                    avatarUrl: extractImageUrl(cObj, "avatarUrl", "avatar", "photo", "image")
                ))
            }
        }

        var audioLangs: [String] = []
        var dubVersions: [DubVersion] = []
        let dubsArr = (dataNode["dubs"] as? [Any]) ?? (subject["dubs"] as? [Any]) ?? (resourceObj?["dubs"] as? [Any])
        if let dubsArr {
            for elem in dubsArr {
                if let s = elem as? String {
                    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !t.isEmpty { audioLangs.append(t) }
                } else if let d = elem as? [String: Any] {
                    let label = firstNonBlank(d, "lanName", "language", "name", "title")
                    let subId = firstNonBlank(d, "subjectId", "id")
                    let dPath = firstNonBlank(d, "detailPath", "slug")
                    if !label.isEmpty { audioLangs.append(label) }
                    if !subId.isEmpty && !label.isEmpty {
                        dubVersions.append(DubVersion(subjectId: subId, detailPath: dPath, label: label))
                    }
                }
            }
        }

        var embeddedStreams = parseStreamsFromObject(dataNode)
        let trailerAddr = ((subject["trailer"] as? [String: Any]) ?? (dataNode["trailer"] as? [String: Any]))?["videoAddress"] as? [String: Any]
        let trailerUrl = trailerAddr.map { firstNonBlank($0, "url", "playUrl", "mp4") } ?? ""
        if embeddedStreams.isEmpty && trailerUrl.hasPrefix("http") {
            embeddedStreams.append(StreamOption(
                id: "trailer_\(parsedItem.id)",
                label: "Official Trailer",
                quality: "Trailer",
                url: trailerUrl,
                format: "MP4",
                headers: [
                    "User-Agent": MovieBoxDirectClient.chromeUserAgent,
                    "Referer": MovieBoxDirectClient.defaultReferer
                ]
            ))
        }
        let embeddedCaptions = parseCaptionsFromObject(dataNode)

        var seenLang = Set<String>()
        var seenDub = Set<String>()
        return MediaDetail(
            item: parsedItem,
            synopsis: synopsis,
            durationText: durText,
            seasonCount: max(seasons.count, intValue(subject, "seasonCount") ?? 0),
            seasons: seasons,
            cast: Array(cast.prefix(16)),
            audioLanguages: audioLangs.filter { seenLang.insert($0).inserted },
            dubVersions: dubVersions.filter { seenDub.insert($0.subjectId).inserted },
            streams: embeddedStreams,
            captions: embeddedCaptions
        )
    }

    static func parseStreams(_ data: Data, workerBaseUrl: String = "") -> ([StreamOption], [CaptionTrack]) {
        guard let root = jsonObject(from: data) else { return ([], []) }
        let dataNode = (root["data"] as? [String: Any]) ?? root
        return (parseStreamsFromObject(dataNode, workerBaseUrl: workerBaseUrl), parseCaptionsFromObject(dataNode))
    }

    private static func parseStreamsFromObject(_ data: [String: Any], workerBaseUrl: String = "") -> [StreamOption] {
        var out: [StreamOption] = []
        var seenUrls = Set<String>()

        func normalizeUrl(_ raw: String) -> String {
            let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if t.hasPrefix("http://") || t.hasPrefix("https://") { return t }
            if t.hasPrefix("/") && workerBaseUrl.hasPrefix("http") {
                return workerBaseUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + t
            }
            return ""
        }

        func extractHeaders(_ obj: [String: Any]) -> [String: String] {
            var map: [String: String] = [:]
            let rootRef = firstNonBlank(data, "referer", "Referer")
            if rootRef.hasPrefix("http") { map["Referer"] = rootRef }
            let objRef = firstNonBlank(obj, "referer", "Referer")
            if objRef.hasPrefix("http") { map["Referer"] = objRef }
            if let hObj = (obj["headers"] as? [String: Any]) ?? (data["headers"] as? [String: Any]) {
                for (k, v) in hObj {
                    if let sv = v as? String, !sv.isEmpty { map[k] = sv }
                }
            }
            return map
        }

        func addStream(rawUrl: String, quality: String, label: String, id: String, format: String, audio: String, size: String, headers: [String: String]) {
            let url = normalizeUrl(rawUrl)
            guard !url.isEmpty, seenUrls.insert(url).inserted else { return }
            let lower = url.lowercased()
            let fmt = format.isEmpty ? (lower.contains(".m3u8") ? "HLS" : (lower.contains(".mpd") ? "DASH" : "MP4")) : format
            out.append(StreamOption(
                id: id.isEmpty ? "stream_\(out.count)" : id,
                label: label.isEmpty ? (quality.isEmpty ? "Auto HD" : quality) : label,
                quality: quality.isEmpty ? "HD" : quality,
                url: url,
                format: fmt,
                audioLanguage: audio,
                sizeText: size,
                headers: headers
            ))
        }

        func parseArray(_ arr: [[String: Any]], sourceTag: String = "") {
            for obj in arr {
                var quality = firstNonBlank(obj, "resolutions", "resolution", "quality", "label", "name")
                if !quality.isEmpty && quality.allSatisfy({ $0.isNumber }) { quality += "p" }
                let audio = firstNonBlank(obj, "audio", "language", "lanName", "dub")
                let baseLabel = [quality, audio, sourceTag].filter { !$0.isEmpty }.joined(separator: " • ")
                let streamId = firstNonBlank(obj, "id", "streamId")
                let format = firstNonBlank(obj, "format", "type")
                let size = firstNonBlank(obj, "size", "fileSize")
                let headers = extractHeaders(obj)

                let proxyUrl = firstNonBlank(obj, "proxyUrl", "proxy", "streamProxy", "proxyStreamUrl", "workerUrl")
                if !proxyUrl.isEmpty {
                    addStream(rawUrl: proxyUrl, quality: quality, label: "\(quality.isEmpty ? "HD" : quality) • Proxy", id: streamId, format: format, audio: audio, size: size, headers: headers)
                }
                let url = firstNonBlank(obj, "url", "streamUrl", "playUrl", "file", "src", "hls", "mp4")
                if !url.isEmpty {
                    addStream(rawUrl: url, quality: quality, label: baseLabel, id: streamId, format: format, audio: audio, size: size, headers: headers)
                }
            }
        }

        for k in ["streams", "processedSources", "sources", "links", "downloads", "qualities", "urls", "files", "items"] {
            if let arr = data[k] as? [[String: Any]] { parseArray(arr) }
        }
        for (srcKey, tag) in [("moviebox", "S1"), ("movielinkbd", "S2")] {
            if let sub = data[srcKey] as? [String: Any] {
                for k in ["streams", "processedSources", "sources", "links", "urls"] {
                    if let arr = sub[k] as? [[String: Any]] { parseArray(arr, sourceTag: tag) }
                }
            }
        }
        let directUrl = firstNonBlank(data, "streamUrl", "playUrl", "url", "hls", "mp4", "videoUrl")
        if !directUrl.isEmpty {
            let q = firstNonBlank(data, "quality", "resolution")
            addStream(rawUrl: directUrl, quality: q.isEmpty ? "HD" : q, label: "Direct Stream", id: "direct", format: "", audio: "", size: "", headers: extractHeaders(data))
        }
        return out
    }

    static func parseCaptions(_ data: Data) -> [CaptionTrack] {
        guard let root = jsonObject(from: data) else { return [] }
        let dataNode = (root["data"] as? [String: Any]) ?? root
        return parseCaptionsFromObject(dataNode)
    }

    private static func parseCaptionsFromObject(_ data: [String: Any]) -> [CaptionTrack] {
        guard let arr = (data["captions"] as? [[String: Any]])
            ?? (data["subtitles"] as? [[String: Any]])
            ?? (data["tracks"] as? [[String: Any]]) else { return [] }
        var out: [CaptionTrack] = []
        var seen = Set<String>()
        for (i, obj) in arr.enumerated() {
            let url = firstNonBlank(obj, "url", "src", "file", "subtitleUrl")
            if !url.hasPrefix("http") || !seen.insert(url).inserted { continue }
            let lang = firstNonBlank(obj, "lan", "lang", "language", "code")
            let finalLang = lang.isEmpty ? "en" : lang
            let lbl = firstNonBlank(obj, "lanName", "label", "name", "language")
            let cid = firstNonBlank(obj, "id")
            out.append(CaptionTrack(
                id: cid.isEmpty ? "cap_\(i)" : cid,
                language: finalLang,
                label: lbl.isEmpty ? finalLang.uppercased() : lbl,
                url: url
            ))
        }
        return out
    }

    static func parseStaffDetail(_ data: Data, fallbackMember: CastMember, safeMode: Bool) -> StaffDetail {
        guard let root = jsonObject(from: data) else { return StaffDetail(member: fallbackMember) }
        let dataNode = (root["data"] as? [String: Any]) ?? root
        let staffObj = (dataNode["staff"] as? [String: Any]) ?? (dataNode["person"] as? [String: Any]) ?? dataNode
        let name = firstNonBlank(staffObj, "name", "title")
        let role = firstNonBlank(staffObj, "job", "role", "profession", "character")
        let avatar = extractImageUrl(staffObj, "avatarUrl", "avatar", "photo", "image")
        let bio = firstNonBlank(staffObj, "description", "biography", "bio", "intro", "overview")
        let works = parseMediaList(data, safeMode: safeMode, defaultSource: "moviebox")
        return StaffDetail(
            member: CastMember(
                id: fallbackMember.id,
                name: name.isEmpty ? fallbackMember.name : name,
                role: role.isEmpty ? fallbackMember.role : role,
                avatarUrl: avatar.isEmpty ? fallbackMember.avatarUrl : avatar
            ),
            bio: bio,
            works: works
        )
    }
}
