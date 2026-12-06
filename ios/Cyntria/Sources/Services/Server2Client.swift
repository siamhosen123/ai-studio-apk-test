import Foundation

final class Server2Client {
    static let shared = Server2Client()
    static let source = "movielinkbd"
    static let defaultUrl = "https://cinedor-server2.khanbhai19u.workers.dev"
    private let ua = MovieBoxDirectClient.chromeUserAgent

    private var baseUrl: String = defaultUrl
    private var backups: [String] = [defaultUrl]
    private var lastGood: [String: [String: Any]] = [:]
    private let lock = NSLock()
    private let session: URLSession

    struct DetailResult {
        let title: String
        let poster: String
        let synopsis: String
        let referer: String
        let streams: [StreamOption]
        let episodes: [EpisodeInfo]
        let episodePaths: [String: String]
        let episodeStreams: [String: [StreamOption]]
    }

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 12
        cfg.timeoutIntervalForResource = 25
        self.session = URLSession(configuration: cfg)
    }

    func updateBaseUrls(_ raw: String) {
        let list = raw
            .components(separatedBy: CharacterSet(charactersIn: ", \n;"))
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")) }
            .filter { $0.hasPrefix("https://") }
        lock.lock()
        baseUrl = list.first ?? Self.defaultUrl
        var b = Array(list.dropFirst())
        b.append(Self.defaultUrl)
        var seen = Set<String>()
        backups = b.filter { seen.insert($0).inserted }
        lock.unlock()
    }

    private func fetch(base: String, path: String) async -> [String: Any]? {
        let cleanBase = base.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        guard let url = URL(string: cleanBase + path) else { return nil }
        var req = URLRequest(url: url)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let json = CinePulseJsonParser.jsonObject(from: data) else { return nil }
        return json
    }

    private func snapshotConfigAndCache(for path: String) -> (String, [String], [String: Any]?) {
        lock.lock()
        defer { lock.unlock() }
        let main = baseUrl
        let bks = backups.filter { $0 != main }
        let cached = lastGood[path]
        return (main, bks, cached)
    }

    private func storeCachedResponse(_ json: [String: Any], for path: String) {
        lock.lock()
        lastGood[path] = json
        lock.unlock()
    }

    private func get(_ path: String) async -> [String: Any]? {
        let (main, bks, cached) = snapshotConfigAndCache(for: path)

        for b in [main, main] + bks {
            if let j = await fetch(base: b, path: path), j["error"] == nil {
                let itemsArr = j["items"] as? [[String: Any]]
                if itemsArr == nil || !(itemsArr?.isEmpty ?? true) {
                    storeCachedResponse(j, for: path)
                    return j
                }
            }
        }
        if let cached {
            return cached
        }
        return await fetch(base: Self.defaultUrl, path: path)
    }

    private func parseItems(_ j: [String: Any]?) -> [MediaItem] {
        guard let arr = j?["items"] as? [[String: Any]] else { return [] }
        var out: [MediaItem] = []
        var seenId = Set<String>()
        var seenTitle = Set<String>()
        let seriesRegex = try? NSRegularExpression(pattern: "season|episode|\\bS\\d+|web.?series", options: [.caseInsensitive])
        let yearRegex = try? NSRegularExpression(pattern: "(19|20)\\d{2}", options: [])

        for o in arr {
            let path = CinePulseJsonParser.firstNonBlank(o, "path")
            let title = CinePulseJsonParser.firstNonBlank(o, "title")
            if path.isEmpty || title.isEmpty { continue }
            let hasSeriesKeyword = seriesRegex?.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)) != nil
            let isSeries = !path.hasPrefix("/movie/") &&
                (path.hasPrefix("/series/") || path.hasPrefix("/drama/") || path.hasPrefix("/anime/") || hasSeriesKeyword)
            let poster = CinePulseJsonParser.firstNonBlank(o, "poster")
            var year = ""
            if let m = yearRegex?.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)),
               let r = Range(m.range, in: title) {
                year = String(title[r])
            }
            if seenId.insert(path).inserted && seenTitle.insert(title.lowercased()).inserted {
                out.append(MediaItem(
                    id: path,
                    title: title,
                    posterUrl: poster,
                    backdropUrl: poster,
                    mediaType: isSeries ? .series : .movie,
                    source: Self.source,
                    year: year,
                    detailPath: path
                ))
            }
        }
        return out
    }

    func home() async -> [MediaItem] {
        parseItems(await get("/home"))
    }

    func list(page: Int) async -> [MediaItem] {
        parseItems(await get("/list?page=\(max(1, page))"))
    }

    func kindOf(_ item: MediaItem) -> String {
        if item.id.hasPrefix("/series/") { return "tv" }
        if item.id.hasPrefix("/anime/") { return "anime" }
        if item.id.hasPrefix("/drama/") { return "drama" }
        return "movies"
    }

    func catalog(kind: String, page: Int) async -> [MediaItem] {
        let per = 3
        let first = (max(1, page) - 1) * per + 1
        var combined: [MediaItem] = []
        await withTaskGroup(of: [MediaItem].self) { group in
            for p in first..<(first + per) {
                group.addTask { await self.list(page: p) }
            }
            for await chunk in group {
                combined.append(contentsOf: chunk)
            }
        }
        var seen = Set<String>()
        return combined.filter { item in
            let matchesKind = kind.isEmpty || kindOf(item) == kind || (kind == "tv" && kindOf(item) == "drama")
            return matchesKind && seen.insert(item.id).inserted
        }
    }

    func search(query: String) async -> [MediaItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, let enc = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return [] }
        return parseItems(await get("/search?q=\(enc)"))
    }

    func detail(path: String) async -> DetailResult? {
        guard !path.isEmpty, let enc = path.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let j = await get("/detail?path=\(enc)"), j["error"] == nil else { return nil }

        let referer = CinePulseJsonParser.firstNonBlank(j, "referer").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        var headers: [String: String] = ["User-Agent": ua]
        if !referer.isEmpty { headers["Referer"] = "\(referer)/" }

        func parseStreamsArr(_ arr: [[String: Any]]?, prefix: String) -> [StreamOption] {
            guard let arr else { return [] }
            return arr.enumerated().compactMap { i, o in
                let url = CinePulseJsonParser.firstNonBlank(o, "url")
                guard url.hasPrefix("http") else { return nil }
                let hls = CinePulseJsonParser.firstNonBlank(o, "type").caseInsensitiveCompare("hls") == .orderedSame
                    || url.contains(".m3u8") || url.contains("/m/")
                let q = CinePulseJsonParser.firstNonBlank(o, "quality")
                let quality = q.isEmpty ? (hls ? "Auto" : "HD") : q
                return StreamOption(
                    id: "\(prefix)_\(i)",
                    label: "\(quality) • Server 2",
                    quality: quality,
                    url: url,
                    format: hls ? "HLS" : "MP4",
                    headers: headers
                )
            }
        }

        let streams = parseStreamsArr(j["streams"] as? [[String: Any]], prefix: "s2")
        let eArr = (j["episodes"] as? [[String: Any]]) ?? []
        var paths: [String: String] = [:]
        var epStreams: [String: [StreamOption]] = [:]
        var episodes: [EpisodeInfo] = []
        var seenEp = Set<String>()

        for o in eArr {
            let se = max(1, CinePulseJsonParser.intValue(o, "season") ?? 1)
            let ep = CinePulseJsonParser.intValue(o, "episode") ?? 0
            if ep <= 0 { continue }
            let key = "\(se)_\(ep)"
            let p = CinePulseJsonParser.firstNonBlank(o, "path")
            if !p.isEmpty { paths[key] = p }
            let sList = parseStreamsArr(o["streams"] as? [[String: Any]], prefix: "s2e\(se)_\(ep)")
            if !sList.isEmpty { epStreams[key] = sList }
            if seenEp.insert(key).inserted {
                let t = CinePulseJsonParser.firstNonBlank(o, "title")
                episodes.append(EpisodeInfo(season: se, episode: ep, title: t.isEmpty ? "Episode \(ep)" : t))
            }
        }

        return DetailResult(
            title: CinePulseJsonParser.firstNonBlank(j, "title"),
            poster: CinePulseJsonParser.firstNonBlank(j, "poster"),
            synopsis: CinePulseJsonParser.firstNonBlank(j, "synopsis"),
            referer: referer,
            streams: streams,
            episodes: episodes,
            episodePaths: paths,
            episodeStreams: epStreams
        )
    }

    private func detailFor(_ item: MediaItem) async -> DetailResult? {
        let p = item.detailPath.isEmpty ? item.id : item.detailPath
        if let d = await detail(path: p), (!d.title.isEmpty || !d.streams.isEmpty) {
            return d
        }
        let name = item.title.components(separatedBy: " (").first?.components(separatedBy: " [").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard name.count >= 2 else { return nil }
        let hits = await search(query: name)
        func norm(_ t: String) -> String {
            t.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
        }
        let target = norm(item.title)
        let prefix = norm(name)
        let best = hits.first(where: { norm($0.title) == target })
            ?? hits.first(where: { norm($0.title).hasPrefix(prefix) && kindOf($0) == kindOf(item) })
        guard let best else { return nil }
        return await detail(path: best.id)
    }

    func mediaDetail(item: MediaItem) async -> MediaDetail? {
        guard let d = await detailFor(item) else { return nil }
        let grouped = Dictionary(grouping: d.episodes, by: { $0.season })
        let seasons = grouped.keys.sorted().map { se in
            SeasonInfo(seasonNumber: se, title: "Season \(se)", episodes: (grouped[se] ?? []).sorted { $0.episode < $1.episode })
        }
        var fixed = item
        if fixed.title.isEmpty { fixed.title = d.title }
        if fixed.posterUrl.isEmpty { fixed.posterUrl = d.poster }
        if fixed.backdropUrl.isEmpty { fixed.backdropUrl = d.poster }
        if fixed.description.isEmpty { fixed.description = d.synopsis }
        if !seasons.isEmpty { fixed.mediaType = .series }
        return MediaDetail(
            item: fixed,
            synopsis: d.synopsis,
            seasonCount: seasons.count,
            seasons: seasons,
            streams: d.streams
        )
    }

    func streams(item: MediaItem, season: Int, episode: Int) async -> [StreamOption] {
        guard let main = await detailFor(item) else { return [] }
        if episode > 0 {
            let key = "\(max(1, season))_\(episode)"
            if let s = main.episodeStreams[key] { return s }
            if let fallback = main.episodeStreams.first(where: { $0.key.hasSuffix("_\(episode)") })?.value {
                return fallback
            }
        }
        if episode <= 0 || main.episodePaths.isEmpty { return main.streams }
        let key = "\(max(1, season))_\(episode)"
        if let epPath = main.episodePaths[key], let epDetail = await detail(path: epPath), !epDetail.streams.isEmpty {
            return epDetail.streams
        }
        return main.streams
    }
}
