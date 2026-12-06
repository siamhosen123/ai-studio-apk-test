import Foundation
import CryptoKit

final class MovieBoxDirectClient {
    static let shared = MovieBoxDirectClient()

    static let primaryHosts = [
        "https://h5-api.aoneroom.com",
        "https://moviebox01.com",
        "https://movie-box.co",
        "https://themoviebox.xyz"
    ]
    static let sportsHost = "https://h5-sport-api.aoneroom.com"
    static let chromeUserAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
    static let defaultReferer = "https://movie-box.co/"

    static let chromeVideoHeaders: [String: String] = [
        "Accept": "*/*",
        "Accept-Language": "en-US,en;q=0.9",
        "Sec-Fetch-Dest": "video",
        "Sec-Fetch-Mode": "no-cors",
        "Sec-Fetch-Site": "cross-site",
        "sec-ch-ua": "\"Google Chrome\";v=\"131\", \"Chromium\";v=\"131\", \"Not_A Brand\";v=\"24\"",
        "sec-ch-ua-mobile": "?0",
        "sec-ch-ua-platform": "\"Windows\""
    ]

    private let session: URLSession
    private var preferredHostIndex = 0
    private var sessionBearerToken = ""
    private let lock = NSLock()

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 18
        cfg.httpMaximumConnectionsPerHost = 12
        self.session = URLSession(configuration: cfg)
    }

    func rotatePreferredHost() {
        lock.lock()
        preferredHostIndex = (preferredHostIndex + 1) % Self.primaryHosts.count
        lock.unlock()
    }

    private func orderedHosts() -> [(Int, String)] {
        lock.lock()
        let start = max(0, min(preferredHostIndex, Self.primaryHosts.count - 1))
        lock.unlock()
        return (0..<Self.primaryHosts.count).map { offset in
            let idx = (start + offset) % Self.primaryHosts.count
            return (idx, Self.primaryHosts[idx])
        }
    }

    func generateClientToken(clockOffsetSec: Int64 = 0) -> String {
        let ts = Int64(Date().timeIntervalSince1970) + clockOffsetSec
        let reversed = String(String(ts).reversed())
        let digest = Insecure.MD5.hash(data: Data(reversed.utf8)).map { String(format: "%02x", $0) }.joined()
        return "\(ts),\(digest)"
    }

    static func buildDetailReferer(subjectId: String, detailPath: String) -> String {
        let clean = detailPath.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")).isEmpty
            ? "movie"
            : detailPath.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        return subjectId.isEmpty ? defaultReferer : "https://movie-box.co/movies/\(clean)?id=\(subjectId)"
    }

    static func cleanSearchTitle(_ raw: String) -> String {
        var s = raw
        if let r1 = try? NSRegularExpression(pattern: "\\[[^\\]]*\\]") {
            s = r1.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: " ")
        }
        if let r2 = try? NSRegularExpression(pattern: "\\(\\d{4}\\)") {
            s = r2.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: " ")
        }
        return s.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func attachPlaybackHeaders(_ streams: [StreamOption], preferredReferer: String = defaultReferer) -> [StreamOption] {
        streams.map { opt in
            var merged: [String: String] = [
                "User-Agent": chromeUserAgent
            ]
            if !preferredReferer.isEmpty { merged["Referer"] = preferredReferer }
            for (k, v) in chromeVideoHeaders { merged[k] = v }
            for (k, v) in opt.headers {
                let lowerV = v.lowercased()
                let isBlockedRef = k.caseInsensitiveCompare("Referer") == .orderedSame &&
                    (lowerV.contains("fmoviesunblocked") || lowerV.contains("aoneroom.com") || lowerV.contains("moviebox.ph"))
                if k.caseInsensitiveCompare("Origin") != .orderedSame && !isBlockedRef && !v.isEmpty {
                    merged[k] = v
                }
            }
            var copy = opt
            copy.headers = merged
            return copy
        }
    }

    private func captureSessionToken(from response: HTTPURLResponse) {
        for (k, v) in response.allHeaderFields {
            let key = String(describing: k).lowercased()
            let val = String(describing: v)
            if key == "x-user", let data = val.data(using: .utf8),
               let obj = CinePulseJsonParser.jsonObject(from: data),
               let tok = obj["token"] as? String, !tok.isEmpty {
                lock.lock(); sessionBearerToken = tok; lock.unlock()
                return
            }
            if key == "set-cookie", let range = val.range(of: "token=([^;]+)", options: .regularExpression) {
                let sub = String(val[range]).replacingOccurrences(of: "token=", with: "")
                if !sub.isEmpty {
                    lock.lock(); sessionBearerToken = sub; lock.unlock()
                    return
                }
            }
        }
    }

    private func currentBearerToken() -> String {
        lock.lock()
        defer { lock.unlock() }
        return sessionBearerToken
    }

    private func clearBearerToken() {
        lock.lock()
        sessionBearerToken = ""
        lock.unlock()
    }

    private func setPreferredHost(_ hostIdx: Int) {
        lock.lock()
        preferredHostIndex = hostIdx
        lock.unlock()
    }

    private func confirmTokenAndSetPreferredHost(_ hostIdx: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let hasToken = !sessionBearerToken.isEmpty
        if hasToken { preferredHostIndex = hostIdx }
        return hasToken
    }

    private func bootstrapSessionToken(lang: String = "en") async {
        for (hostIdx, host) in orderedHosts() {
            guard let url = URL(string: "\(host)/wefeed-h5api-bff/subject/everyone-search") else { continue }
            var req = URLRequest(url: url)
            req.httpMethod = "GET"
            req.setValue(Self.chromeUserAgent, forHTTPHeaderField: "User-Agent")
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue(Self.defaultReferer, forHTTPHeaderField: "Referer")
            req.setValue("{\"timezone\":\"Asia/Dhaka\"}", forHTTPHeaderField: "X-Client-Info")
            req.setValue("0", forHTTPHeaderField: "X-Vip-Restrict")
            req.setValue("1", forHTTPHeaderField: "X-No-High-Risk-Restrict")
            req.setValue(lang.isEmpty ? "en" : lang, forHTTPHeaderField: "X-Request-Lang")
            req.setValue(generateClientToken(), forHTTPHeaderField: "X-Client-Token")
            req.setValue("103.106.238.10", forHTTPHeaderField: "X-Forwarded-For")
            req.setValue("103.106.238.10", forHTTPHeaderField: "X-Real-IP")

            if let (_, resp) = try? await session.data(for: req), let http = resp as? HTTPURLResponse {
                captureSessionToken(from: http)
                if confirmTokenAndSetPreferredHost(hostIdx) { return }
            }
        }
    }

    private func mbRequest(
        path: String,
        queryParams: [String: String] = [:],
        method: String = "GET",
        jsonBody: [String: Any]? = nil,
        lang: String = "en",
        referer: String = defaultReferer,
        sports: Bool = false,
        requireBearer: Bool = false
    ) async throws -> (Data, Int) {
        if requireBearer && !sports && currentBearerToken().isEmpty {
            await bootstrapSessionToken(lang: lang)
        }

        let hosts: [(Int, String)] = sports ? [(0, Self.sportsHost)] : orderedHosts()
        var lastError: Error = NSError(domain: "MovieBoxDirect", code: -1, userInfo: [NSLocalizedDescriptionKey: "Request failed"])
        var retriedRefresh = false

        for (hostIdx, host) in hosts {
            for _ in 0..<2 {
                guard var comps = URLComponents(string: host + path) else { break }
                if !queryParams.isEmpty {
                    comps.queryItems = queryParams.filter { !$0.value.isEmpty }.map { URLQueryItem(name: $0.key, value: $0.value) }
                }
                guard let url = comps.url else { break }

                var req = URLRequest(url: url)
                req.httpMethod = method
                req.setValue(Self.chromeUserAgent, forHTTPHeaderField: "User-Agent")
                req.setValue("application/json", forHTTPHeaderField: "Accept")
                req.setValue(referer, forHTTPHeaderField: "Referer")
                if let refURL = URL(string: referer), let sch = refURL.scheme, let hst = refURL.host {
                    req.setValue("\(sch)://\(hst)", forHTTPHeaderField: "Origin")
                } else {
                    req.setValue("https://moviebox01.com", forHTTPHeaderField: "Origin")
                }
                req.setValue("{\"timezone\":\"Asia/Dhaka\"}", forHTTPHeaderField: "X-Client-Info")
                req.setValue("0", forHTTPHeaderField: "X-Vip-Restrict")
                req.setValue("1", forHTTPHeaderField: "X-No-High-Risk-Restrict")
                req.setValue(lang.isEmpty ? "en" : lang, forHTTPHeaderField: "X-Request-Lang")
                req.setValue("103.106.238.10", forHTTPHeaderField: "X-Forwarded-For")
                req.setValue("103.106.238.10", forHTTPHeaderField: "X-Real-IP")

                let bearer = currentBearerToken()
                if !sports && !bearer.isEmpty {
                    req.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
                } else {
                    req.setValue(generateClientToken(), forHTTPHeaderField: "X-Client-Token")
                }

                if method == "POST" {
                    req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
                    req.httpBody = try? JSONSerialization.data(withJSONObject: jsonBody ?? [:], options: [])
                }

                let start = Date()
                do {
                    let (data, resp) = try await session.data(for: req)
                    let latency = Int(Date().timeIntervalSince(start) * 1000)
                    guard let http = resp as? HTTPURLResponse else { break }
                    captureSessionToken(from: http)

                    if !(200...299).contains(http.statusCode) || data.isEmpty {
                        let bodyStr = String(data: data, encoding: .utf8) ?? ""
                        let tokenRejected = !sports && (http.statusCode == 400 || http.statusCode == 401)
                            && bodyStr.localizedCaseInsensitiveContains("invalid token")
                        if tokenRejected && !retriedRefresh {
                            retriedRefresh = true
                            clearBearerToken()
                            await bootstrapSessionToken(lang: lang)
                            continue
                        }
                        lastError = NSError(domain: "MovieBoxDirect", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
                        break
                    }

                    if let parsed = CinePulseJsonParser.jsonObject(from: data),
                       (parsed["code"] as? Int == 0 || parsed["data"] != nil) {
                        if !sports {
                            setPreferredHost(hostIdx)
                        }
                        return (data, latency)
                    }
                    break
                } catch {
                    lastError = error
                    break
                }
            }
        }
        throw lastError
    }

    private func fetchHomeParsed(lang: String, safeMode: Bool) async -> HomeFeed? {
        guard let (data, _) = try? await mbRequest(path: "/wefeed-h5api-bff/home", queryParams: ["host": "movie-box.co"], lang: lang) else { return nil }
        return CinePulseJsonParser.parseHomeFeed(data, safeMode: safeMode)
    }

    func getHome(lang: String = "en", safeMode: Bool = true) async throws -> HomeFeed {
        async let homeTask = fetchHomeParsed(lang: lang, safeMode: safeMode)
        async let sportsTask = (try? await getSportsMatches()) ?? []
        async let upcomingTask = (try? await getUpcoming(page: 1, lang: lang, safeMode: safeMode)) ?? []
        async let trendingTask = (try? await getTrending(page: 1, lang: lang, safeMode: safeMode)) ?? []

        let parsed = await homeTask
        let sports = await sportsTask
        let upcoming = await upcomingTask
        let trending = await trendingTask

        if var feed = parsed, (!feed.banners.isEmpty || !feed.sections.isEmpty) {
            if feed.sportsMatches.isEmpty { feed.sportsMatches = sports }
            if feed.upcomingItems.isEmpty { feed.upcomingItems = upcoming }
            feed.trendingItems = trending
            return feed
        }
        if !trending.isEmpty {
            return HomeFeed(
                banners: Array(trending.prefix(6)),
                sections: [],
                sportsMatches: sports,
                upcomingItems: upcoming,
                trendingItems: trending
            )
        }
        throw NSError(domain: "MovieBoxDirect", code: -2, userInfo: [NSLocalizedDescriptionKey: "Direct hosts returned empty feed"])
    }

    func getTrending(page: Int = 1, lang: String = "en", safeMode: Bool = true) async throws -> [MediaItem] {
        let (data, _) = try await mbRequest(path: "/wefeed-h5api-bff/subject/trending", queryParams: ["page": "\(page)", "perPage": "28"], lang: lang)
        return CinePulseJsonParser.parseMediaList(data, safeMode: safeMode, defaultSource: "moviebox")
    }

    func getRanking(page: Int = 1, lang: String = "en", safeMode: Bool = true) async throws -> [MediaItem] {
        let (data, _) = try await mbRequest(path: "/wefeed-h5api-bff/ranking-list/content", queryParams: ["id": "872031290915189720", "page": "\(page)", "perPage": "20"], lang: lang)
        return CinePulseJsonParser.parseMediaList(data, safeMode: safeMode, defaultSource: "moviebox")
    }

    func getUpcoming(page: Int = 1, lang: String = "en", safeMode: Bool = true) async throws -> [MediaItem] {
        let (data, _) = try await mbRequest(path: "/wefeed-h5api-bff/upcoming-subject-list", queryParams: ["page": "\(page)", "perPage": "24"], lang: lang)
        return CinePulseJsonParser.parseMediaList(data, safeMode: safeMode, defaultSource: "moviebox")
    }

    func getSportsMatches() async throws -> [SportsMatch] {
        let (data, _) = try await mbRequest(path: "/wefeed-h5api-bff/live/match-list-v5", sports: true)
        return CinePulseJsonParser.parseSportsMatches(data)
    }

    private func fetchReelsPath(_ path: String, page: Int, perPage: String, lang: String, safeMode: Bool) async -> [ReelItem] {
        guard let (d, _) = try? await mbRequest(path: path, queryParams: ["page": "\(page)", "perPage": perPage], lang: lang) else { return [] }
        return CinePulseJsonParser.parseDirectReels(d, safeMode: safeMode)
    }

    func getReels(page: Int = 1, lang: String = "en", safeMode: Bool = true) async -> [ReelItem] {
        async let tTask = fetchReelsPath("/wefeed-h5api-bff/subject/trending", page: page, perPage: "24", lang: lang, safeMode: safeMode)
        async let uTask = fetchReelsPath("/wefeed-h5api-bff/upcoming-subject-list", page: page, perPage: "20", lang: lang, safeMode: safeMode)
        let combined = await (tTask + uTask)
        var seen = Set<String>()
        return combined.filter { seen.insert($0.videoUrl).inserted }
    }

    func getHotSearch(lang: String = "en", safeMode: Bool = true) async throws -> [String] {
        let (data, _) = try await mbRequest(path: "/wefeed-h5api-bff/subject/everyone-search", lang: lang)
        return CinePulseJsonParser.parseSuggestions(data, safeMode: safeMode)
    }

    func search(keyword: String, page: Int = 1, lang: String = "en", safeMode: Bool = true) async throws -> [MediaItem] {
        let payload: [String: Any] = ["keyword": keyword, "page": page, "perPage": 24, "subjectType": 0]
        let (data, _) = try await mbRequest(path: "/wefeed-h5api-bff/subject/search", method: "POST", jsonBody: payload, lang: lang, requireBearer: true)
        return CinePulseJsonParser.parseMediaList(data, safeMode: safeMode, defaultSource: "moviebox")
    }

    func suggest(keyword: String, lang: String = "en", safeMode: Bool = true) async throws -> [String] {
        let payload: [String: Any] = ["keyword": keyword, "perPage": 10]
        let (data, _) = try await mbRequest(path: "/wefeed-h5api-bff/subject/search-suggest", method: "POST", jsonBody: payload, lang: lang)
        return CinePulseJsonParser.parseSuggestions(data, safeMode: safeMode)
    }

    func filter(category: String, genre: String, year: String, page: Int = 1, lang: String = "en", safeMode: Bool = true, country: String = "") async throws -> [MediaItem] {
        let channelId: Int
        switch category.lowercased() {
        case "tv", "series", "drama", "dramas": channelId = 2
        case "anime": channelId = 6
        case "short", "shorts": channelId = 7
        default: channelId = 1
        }
        var payload: [String: Any] = ["channelId": channelId, "page": page, "perPage": 24, "sort": "ForYou"]
        if !genre.isEmpty && genre.caseInsensitiveCompare("All") != .orderedSame { payload["genre"] = genre }
        if !year.isEmpty && year.caseInsensitiveCompare("All") != .orderedSame { payload["year"] = year }
        if !country.isEmpty { payload["country"] = country }
        let (data, _) = try await mbRequest(path: "/wefeed-h5api-bff/subject/filter", method: "POST", jsonBody: payload, lang: lang)
        return CinePulseJsonParser.parseMediaList(data, safeMode: safeMode, defaultSource: "moviebox")
    }

    func getFilterOptions(lang: String = "en", safeMode: Bool = true) async throws -> FilterOptions {
        let (data, _) = try await mbRequest(path: "/wefeed-h5api-bff/filter", lang: lang)
        return CinePulseJsonParser.parseFilterOptions(data, safeMode: safeMode)
    }

    func getPlatformCatalog(platform: String, page: Int = 1, lang: String = "en", safeMode: Bool = true) async throws -> [MediaItem] {
        let key = platform.lowercased().replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "+", with: "")
        let display: String
        switch key {
        case "netflix": display = "Netflix"
        case "prime", "primevideo": display = "PrimeVideo"
        case "disney": display = "Disney"
        case "apple", "appletv": display = "AppleTV"
        case "viu": display = "Viu"
        case "hulu": display = "Hulu"
        case "zee5": display = "Zee5"
        case "hoichoi": display = "Hoichoi"
        case "showmax": display = "Showmax"
        default: display = platform
        }
        let (data, _) = try await mbRequest(path: "/wefeed-h5api-bff/platform/play-list", queryParams: ["page": "\(page)", "perPage": "6", "platform": display], lang: lang)
        return CinePulseJsonParser.parseMediaList(data, safeMode: safeMode, defaultSource: "moviebox")
    }

    func getRelated(subjectId: String, safeMode: Bool = true) async throws -> [MediaItem] {
        let (data, _) = try await mbRequest(path: "/wefeed-h5api-bff/subject/detail-rec", queryParams: ["subjectId": subjectId, "page": "1", "perPage": "18"])
        return CinePulseJsonParser.parseMediaList(data, safeMode: safeMode, defaultSource: "moviebox")
    }

    private func fetchH5Detail(item: MediaItem, cleanPath: String, lang: String) async -> MediaDetail? {
        guard let (data, _) = try? await mbRequest(
            path: "/wefeed-h5api-bff/detail",
            queryParams: ["detailPath": cleanPath, "subjectId": item.id],
            lang: lang,
            referer: Self.buildDetailReferer(subjectId: item.id, detailPath: cleanPath)
        ) else { return nil }
        return CinePulseJsonParser.parseMediaDetail(data, fallbackItem: item)
    }

    func getDetails(item: MediaItem, lang: String = "en", safeMode: Bool = true) async -> MediaDetail {
        let cleanPath = item.detailPath.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")).isEmpty
            ? "movie"
            : item.detailPath.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))

        async let detailTask = fetchH5Detail(item: item, cleanPath: cleanPath, lang: lang)
        async let relatedTask: [MediaItem] = item.id.isEmpty ? [] : ((try? await getRelated(subjectId: item.id, safeMode: safeMode)) ?? [])

        var h5 = await detailTask ?? MediaDetail(item: item)
        if item.id.allSatisfy({ $0.isNumber }) && (h5.seasons.isEmpty || h5.dubVersions.isEmpty || h5.synopsis.isEmpty) {
            if let native = await fetchNativeMobileSubject(subjectId: item.id) {
                h5 = mergeMobileSubjectIntoDetail(h5, native: native)
            }
        }
        h5.related = await relatedTask
        return h5
    }

    private func fetchNativeMobileSubject(subjectId: String) async -> [String: Any]? {
        guard let url = URL(string: "https://api3.aoneroom.com/wefeed-mobile-bff/subject-api/get?subjectId=\(subjectId)") else { return nil }
        let ts = Int64(Date().timeIntervalSince1970 * 1000)
        let devId = "cyntria00112233445566778899aabbcc"
        let canonical = "GET\napplication/json\napplication/json\n\n\(ts)\n\n/wefeed-mobile-bff/subject-api/get?subjectId=\(subjectId)"
        guard let innerData = Data(base64Encoded: "NzZpUmwwN3MweFNOOWpxbUVXQXQ3OUVCSlp1bElRSXNWNjRGWnIyTw=="),
              let innerB64 = String(data: innerData, encoding: .utf8),
              let secretBytes = Data(base64Encoded: innerB64) else { return nil }
        let key = SymmetricKey(data: secretBytes)
        let mac = HMAC<Insecure.MD5>.authenticationCode(for: Data(canonical.utf8), using: key)
        let sig = "\(ts)|2|" + Data(mac).base64EncodedString()
        let revDigest = Insecure.MD5.hash(data: Data(String(String(ts).reversed()).utf8)).map { String(format: "%02x", $0) }.joined()
        let bootstrapToken = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ1aWQiOjM0NjAxNDA0MzgyNjk3MTY4NjQsImV4cCI6MTgwMTk3ODU1NywiaWF0IjoxNzk0MjAyMjU3fQ.tSv09S1MYBgQe4NnlsRzk7OrYoHG5KZqL9nAIrvxag0"

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("com.community.mbox.in/50020130 (Linux; U; Android 14; en_IN; Pixel 8; Build/UD1A.230803.041; Cronet/145.0.7582.0)", forHTTPHeaderField: "user-agent")
        req.setValue("application/json", forHTTPHeaderField: "accept")
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue("\(ts),\(revDigest)", forHTTPHeaderField: "x-client-token")
        req.setValue(sig, forHTTPHeaderField: "x-tr-signature")
        req.setValue("{\"package_name\":\"com.community.mbox.in\",\"version_name\":\"4.0.03.0920.03\",\"version_code\":50020130,\"os\":\"android\",\"os_version\":\"14\",\"device_id\":\"\(devId)\",\"install_store\":\"official\",\"brand\":\"Google\",\"model\":\"Pixel 8\",\"system_language\":\"en\",\"net\":\"NETWORK_WIFI\",\"region\":\"IN\",\"timezone\":\"Asia/Calcutta\"}", forHTTPHeaderField: "x-client-info")
        req.setValue("0", forHTTPHeaderField: "x-client-status")
        req.setValue("Bearer \(bootstrapToken)", forHTTPHeaderField: "authorization")

        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let root = CinePulseJsonParser.jsonObject(from: data) else { return nil }
        return root["data"] as? [String: Any]
    }

    private func mergeMobileSubjectIntoDetail(_ detail: MediaDetail, native: [String: Any]) -> MediaDetail {
        var out = detail
        if out.synopsis.isEmpty {
            out.synopsis = CinePulseJsonParser.firstNonBlank(native, "description", "overview")
        }
        if out.durationText.isEmpty, let dur = CinePulseJsonParser.intValue(native, "durationSeconds"), dur > 0 {
            out.durationText = "\(dur / 60) min"
        }
        if out.dubVersions.isEmpty, let arr = native["dubs"] as? [[String: Any]] {
            out.dubVersions = arr.compactMap { d in
                let sid = CinePulseJsonParser.firstNonBlank(d, "subjectId")
                let lbl = CinePulseJsonParser.firstNonBlank(d, "lanName")
                let dp = CinePulseJsonParser.firstNonBlank(d, "detailPath")
                guard !sid.isEmpty, !lbl.isEmpty else { return nil }
                return DubVersion(subjectId: sid, detailPath: dp, label: lbl)
            }
            if out.audioLanguages.isEmpty { out.audioLanguages = out.dubVersions.map { $0.label } }
        }
        let isSeries = (CinePulseJsonParser.intValue(native, "subjectType") == 2)
            || ((CinePulseJsonParser.intValue(native, "seNum") ?? 0) > 0)
            || [MediaCategoryType.series, .anime, .drama].contains(out.item.mediaType)
        if out.seasons.isEmpty && isSeries {
            let numSe = max(1, CinePulseJsonParser.intValue(native, "seNum") ?? 1)
            let detectors = native["resourceDetectors"] as? [[String: Any]]
            let totalEp = detectors?.first.flatMap { CinePulseJsonParser.intValue($0, "totalEpisode") } ?? 0
            let perSe = numSe == 1 ? max(totalEp, 12) : (totalEp > 0 ? max(8, (totalEp + numSe - 1) / numSe) : 24)
            out.seasons = (1...numSe).map { se in
                SeasonInfo(
                    seasonNumber: se,
                    title: "Season \(se)",
                    episodes: (1...perSe).map { EpisodeInfo(season: se, episode: $0, title: "Episode \($0)") }
                )
            }
            out.seasonCount = max(out.seasonCount, out.seasons.count)
        }
        return out
    }

    private func fetchStreamEndpoint(path: String, params: [String: String], lang: String, referer: String, fastCdnLabel: Bool) async -> ([StreamOption], [CaptionTrack])? {
        guard let (data, _) = try? await mbRequest(path: path, queryParams: params, lang: lang, referer: referer) else { return nil }
        let (raw, caps) = CinePulseJsonParser.parseStreams(data)
        let labeled = fastCdnLabel ? raw.map { opt in
            StreamOption(id: opt.id, label: "\(opt.quality) • Fast CDN", quality: opt.quality, url: opt.url, format: opt.format, audioLanguage: opt.audioLanguage, sizeText: opt.sizeText, headers: opt.headers)
        } : raw
        return (Self.attachPlaybackHeaders(labeled, preferredReferer: Self.defaultReferer), caps)
    }

    func getStreams(subjectId: String, detailPath: String, se: Int, ep: Int, lang: String = "en") async -> ([StreamOption], [CaptionTrack]) {
        let cleanPath = detailPath.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")).isEmpty
            ? "movie"
            : detailPath.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        let ref = Self.buildDetailReferer(subjectId: subjectId, detailPath: cleanPath)
        let params: [String: String] = [
            "subjectId": subjectId,
            "se": "\(se)",
            "ep": "\(ep)",
            "detailPath": cleanPath,
            "streamSignType": "1"
        ]

        async let playTask = fetchStreamEndpoint(path: "/wefeed-h5api-bff/subject/play", params: params, lang: lang, referer: ref, fastCdnLabel: false)
        async let downloadTask = fetchStreamEndpoint(path: "/wefeed-h5api-bff/subject/download", params: params, lang: lang, referer: ref, fastCdnLabel: true)

        var allStreams: [StreamOption] = []
        var allCaptions: [CaptionTrack] = []
        if let p = await playTask { allStreams.append(contentsOf: p.0); allCaptions.append(contentsOf: p.1) }
        if let d = await downloadTask { allStreams.append(contentsOf: d.0); allCaptions.append(contentsOf: d.1) }

        var seenS = Set<String>()
        var seenC = Set<String>()
        return (
            allStreams.filter { seenS.insert($0.url).inserted },
            allCaptions.filter { seenC.insert($0.url).inserted }
        )
    }

    private func fetchStaffWorks(staffId: String, safeMode: Bool) async -> [MediaItem] {
        guard let (d, _) = try? await mbRequest(path: "/wefeed-h5api-bff/staff/subject-list", queryParams: ["perPage": "24", "page": "1", "staffId": staffId]) else { return [] }
        return CinePulseJsonParser.parseMediaList(d, safeMode: safeMode)
    }

    private func fetchStaffRelated(member: CastMember, safeMode: Bool) async -> StaffDetail? {
        guard let (d, _) = try? await mbRequest(path: "/wefeed-h5api-bff/staff/staff-related", queryParams: ["staffId": member.id]) else { return nil }
        return CinePulseJsonParser.parseStaffDetail(d, fallbackMember: member, safeMode: safeMode)
    }

    func getStaffDetail(member: CastMember, safeMode: Bool = true) async -> StaffDetail {
        if member.id.allSatisfy({ $0.isNumber }) && !member.id.isEmpty {
            async let worksTask = fetchStaffWorks(staffId: member.id, safeMode: safeMode)
            async let infoTask = fetchStaffRelated(member: member, safeMode: safeMode)
            let works = await worksTask
            if var info = await infoTask {
                if info.works.isEmpty { info.works = works }
                return info
            }
            return StaffDetail(member: member, works: works)
        }
        let works = (try? await search(keyword: member.name, page: 1, safeMode: safeMode)) ?? []
        return StaffDetail(member: member, works: works)
    }

    func ping() async -> ApiStatusInfo {
        do {
            let (_, latency) = try await mbRequest(path: "/wefeed-h5api-bff/subject/everyone-search")
            return ApiStatusInfo(isOnline: true, statusText: "Cyntria Direct Active", version: "19-API Upstream", latencyMs: latency)
        } catch {
            return ApiStatusInfo(isOnline: false, statusText: "Offline / Reachability Issue", version: "", latencyMs: 0)
        }
    }
}
