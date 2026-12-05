import Foundation

final class TvChannelsService {
    static let shared = TvChannelsService()

    static let groups = [
        "All", "Bangladesh", "Bangla", "Sports", "News", "Entertainment", "Movies", "Kids", "Music",
        "Documentary", "Devotional", "India", "International"
    ]

    private let indiaURL = "https://iptv-org.github.io/iptv/countries/in.m3u"
    private let logosURL = "https://iptv-org.github.io/api/logos.json"
    private var cachedChannels: [TvChannel]?
    private var logoCache: [String: String]?
    var extraPlaylistUrl: String = ""

    private init() {}

    private func fetchText(_ urlString: String) async -> String? {
        guard let url = URL(string: urlString) else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = 18
        req.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func loadBundledAsset(_ name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "m3u"),
              let txt = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return txt
    }

    func load(force: Bool = false) async -> [TvChannel] {
        if !force, let cachedChannels { return cachedChannels }

        async let indiaTask = fetchText(indiaURL)
        async let extraTask: String? = extraPlaylistUrl.hasPrefix("http") ? fetchText(extraPlaylistUrl) : nil

        let bundled = loadBundledAsset("tv_channels") + "\n" + loadBundledAsset("tv_more")
        let india = (await indiaTask) ?? ""
        let extra = (await extraTask) ?? ""

        let parsed = parse(bundled + "\n" + extra + "\n" + india)
        if !parsed.isEmpty { cachedChannels = parsed }
        return parsed
    }

    func withLogos(_ channels: [TvChannel]) async -> [TvChannel] {
        let logos = await loadLogos()
        guard !logos.isEmpty else { return channels }
        let updated = channels.map { ch -> TvChannel in
            if !ch.logo.isEmpty { return ch }
            var copy = ch
            copy.logo = findLogo(logos: logos, channel: ch)
            return copy
        }
        cachedChannels = updated
        return updated
    }

    private func norm(_ s: String) -> String {
        var out = s.lowercased()
            .replacingOccurrences(of: "&", with: "and")
            .replacingOccurrences(of: "+", with: "plus")
        if let r = try? NSRegularExpression(pattern: "\\b(hd|sd|uhd|4k|tv|channel|television|live|india|uk|bd)\\b", options: []) {
            out = r.stringByReplacingMatches(in: out, range: NSRange(out.startIndex..., in: out), withTemplate: "")
        }
        return out.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map { String($0) }.joined()
    }

    private func findLogo(logos: [String: String], channel: TvChannel) -> String {
        let id = channel.tvgId.lowercased()
        if !id.isEmpty {
            if let exact = logos[id] { return exact }
            if let base = id.components(separatedBy: ".").first, let found = logos["#" + base] { return found }
        }
        let n = norm(channel.name)
        if n.count >= 4, let found = logos["~" + n] { return found }
        return ""
    }

    private func loadLogos() async -> [String: String] {
        if let logoCache { return logoCache }
        guard let url = URL(string: logosURL) else { return [:] }
        var req = URLRequest(url: url)
        req.timeoutInterval = 20
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [:] }

        var best: [String: (Int, String)] = [:]
        func offer(_ key: String, _ score: Int, _ u: String) {
            if (best[key]?.0 ?? -1) < score { best[key] = (score, u) }
        }

        for item in arr {
            let ch = (item["channel"] as? String) ?? ""
            let u = (item["url"] as? String) ?? ""
            guard !ch.isEmpty, u.hasPrefix("http") else { continue }
            let feed = (item["feed"] as? String) ?? ""
            let fmt = (item["format"] as? String) ?? ""
            let width = (item["width"] as? Int) ?? 0
            let isSvg = fmt.caseInsensitiveCompare("SVG") == .orderedSame || u.lowercased().hasSuffix(".svg")
            let score = (feed.isEmpty ? 200_000 : 0) + (isSvg ? 0 : 100_000) + min(max(width, 0), 99_999)
            let id = ch.lowercased()
            offer(id, score, u)
            if let base = id.components(separatedBy: ".").first {
                offer("#" + base, score, u)
            }
            let n = norm(ch.components(separatedBy: ".").first ?? ch)
            if n.count >= 4 { offer("~" + n, score, u) }
        }

        let map = best.mapValues { $0.1 }
        if !map.isEmpty { logoCache = map }
        return map
    }

    func parse(_ text: String) -> [TvChannel] {
        struct Entry {
            let name: String
            let tvgId: String
            let group: String
            let logo: String
            let quality: String
            let ua: String
            let referer: String
            let url: String
        }

        var entries: [Entry] = []
        var info: String?
        var ua = ""
        var ref = ""

        let qRegex = try? NSRegularExpression(pattern: "\\((\\d{3,4}[pi])\\)", options: [])
        let cleanRegex = try? NSRegularExpression(pattern: "\\s*\\(\\d{3,4}[pi]\\)\\s*", options: [])
        let bracketRegex = try? NSRegularExpression(pattern: "\\s*\\[[^\\]]*\\]", options: [])

        func attr(_ key: String, in line: String) -> String {
            guard let r = try? NSRegularExpression(pattern: "\(key)=\"([^\"]*)\""),
                  let m = r.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
                  let rng = Range(m.range(at: 1), in: line) else { return "" }
            return String(line[rng])
        }

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.lowercased().hasPrefix("#extinf") {
                info = line; ua = ""; ref = ""
            } else if line.lowercased().hasPrefix("#extvlcopt:http-user-agent=") {
                ua = line.components(separatedBy: "user-agent=").last?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            } else if line.lowercased().hasPrefix("#extvlcopt:http-referrer=") {
                ref = line.components(separatedBy: "referrer=").last?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            } else if line.lowercased().hasPrefix("http"), let inf = info {
                let title = inf.components(separatedBy: ",").last?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                var quality = ""
                if let m = qRegex?.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)),
                   let r = Range(m.range(at: 1), in: title) {
                    quality = String(title[r]).replacingOccurrences(of: "i", with: "p")
                }
                var name = title
                if let cleanRegex {
                    name = cleanRegex.stringByReplacingMatches(in: name, range: NSRange(name.startIndex..., in: name), withTemplate: " ")
                }
                if let bracketRegex {
                    name = bracketRegex.stringByReplacingMatches(in: name, range: NSRange(name.startIndex..., in: name), withTemplate: "")
                }
                name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty {
                    entries.append(Entry(
                        name: name,
                        tvgId: attr("tvg-id", in: inf),
                        group: attr("group-title", in: inf),
                        logo: attr("tvg-logo", in: inf),
                        quality: quality,
                        ua: ua,
                        referer: ref,
                        url: line
                    ))
                }
                info = nil; ua = ""; ref = ""
            }
        }

        let grouped = Dictionary(grouping: entries) { entry in
            let k = entry.tvgId.isEmpty ? entry.name.lowercased() : entry.tvgId.lowercased()
            return k
        }

        var channels: [TvChannel] = []
        var seenIds = Set<String>()
        for (key, list) in grouped {
            guard let first = list.first else { continue }
            let sorted = list.sorted { a, b in
                let aHttps = a.url.hasPrefix("https")
                let bHttps = b.url.hasPrefix("https")
                if aHttps != bHttps { return aHttps }
                let aq = Int(a.quality.replacingOccurrences(of: "p", with: "")) ?? 0
                let bq = Int(b.quality.replacingOccurrences(of: "p", with: "")) ?? 0
                return aq > bq
            }
            var seenUrl = Set<String>()
            let sources = sorted.compactMap { e -> TvSource? in
                guard seenUrl.insert(e.url).inserted else { return nil }
                return TvSource(url: e.url, quality: e.quality.isEmpty ? "Live" : e.quality, userAgent: e.ua, referer: e.referer)
            }
            let baseId = first.tvgId.components(separatedBy: "@").first ?? first.tvgId
            let country = baseId.contains(".") ? (baseId.components(separatedBy: ".").last ?? "").lowercased() : ""
            let group = Self.groups.contains(first.group) ? first.group : groupOf(first.name)
            let tags = tagsOf(name: first.name, country: country, group: group)
            let cleanId = "tv_" + key.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? String($0) : "_" }.joined()
            guard seenIds.insert(cleanId).inserted else { continue }
            let logo = list.first(where: { !$0.logo.isEmpty })?.logo ?? ""
            channels.append(TvChannel(id: cleanId, name: first.name, group: group, logo: logo, sources: sources, tvgId: baseId, tags: tags))
        }

        return channels.sorted { a, b in
            let aBd = a.tags.contains("Bangladesh")
            let bBd = b.tags.contains("Bangladesh")
            if aBd != bBd { return aBd }
            let aBn = a.tags.contains("Bangla")
            let bBn = b.tags.contains("Bangla")
            if aBn != bBn { return aBn }
            return a.name.lowercased() < b.name.lowercased()
        }
    }

    private func tagsOf(name: String, country: String, group: String) -> Set<String> {
        var s: Set<String> = [group]
        if country == "bd" { s.insert("Bangladesh") }
        if country == "in" { s.insert("India") }
        if !country.isEmpty && country != "bd" && country != "in" { s.insert("International") }
        let n = name.lowercased()
        let banglaKeys = ["bangla", "kolkata", "jalsha", "ananda", "ghanta", "spondon", "aath", "aakaash", "channel s uk"]
        if country == "bd" || banglaKeys.contains(where: { n.contains($0) }) {
            s.insert("Bangla")
        }
        return s
    }

    private func groupOf(_ name: String) -> String {
        let n = name.lowercased()
        func has(_ keys: String...) -> Bool { keys.contains { n.contains($0) } }
        if has("kids", "kidz", "cartoon", "pogo", "nick", "duronto", "yay", "cbbc", "cbeebies", "tiny pop", "jimjam", "mr bean", "planet fun", "baby") || n == "pop" { return "Kids" }
        if has("discovery", "national geographic", "nat geo", "animal planet", "bbc earth", "history", "pbs america", "quest", "foodxp", "travelxp", "master chef") { return "Documentary" }
        if has("sport", "kabaddi", "khel", "dazn", "fifa", "mutv", "hard knocks", "ski tv", "setanta", "gazi", "ptv sports") { return "Sports" }
        if has("iqra", "islam", "eman channel", "takbeer", "noor tv", "deen tv", "ahlulbayt", "madani", "peace tv", "aastha", "bhakti", "sanskar") { return "Devotional" }
        if has("news", "khabar", "samachar", "aaj tak", "ndtv", "times now", "republic", "tv9", "ekhon", "dbc", "somoy", "jamuna", "independent", "ekattor", "channel 24", "cnbc", "wion", "bloomberg", "talktv", "sky news") { return "News" }
        if has("music", "9xm", "mastiii", "beats", "gaane", "mtv", "totalmusic", "afrobeats", "now 80s") { return "Music" }
        if has("movie", "cinema", "cineplex", "flix", "goldmines", "jalsha movies", "talking pictures") { return "Movies" }
        return "Entertainment"
    }
}
