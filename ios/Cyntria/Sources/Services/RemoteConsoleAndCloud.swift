import Foundation
import UIKit

@MainActor
final class RemoteConsoleService: ObservableObject {
    static let shared = RemoteConsoleService()
    static let configUrl = "https://cyntria-web.onrender.com/api/config"
    static let fallbackUrl = "https://raw.githubusercontent.com/siamhosen123/cyntria-apk/main/console/app-config.json"

    @Published var config: ConsoleConfig?

    private init() {}

    func refresh() async {
        let ts = Int(Date().timeIntervalSince1970 / 30)
        if let cfg = await fetchConfig("\(Self.configUrl)?t=\(ts)") {
            config = cfg
            applySideEffects(cfg)
            return
        }
        if let cfg = await fetchConfig("\(Self.fallbackUrl)?t=\(ts)") {
            config = cfg
            applySideEffects(cfg)
        }
    }

    private func applySideEffects(_ cfg: ConsoleConfig) {
        if !cfg.server2Url.isEmpty {
            Server2Client.shared.updateBaseUrls(cfg.server2Url)
        }
        if !cfg.tvPlaylistUrl.isEmpty {
            TvChannelsService.shared.extraPlaylistUrl = cfg.tvPlaylistUrl
        }
    }

    private func fetchConfig(_ urlStr: String) async -> ConsoleConfig? {
        guard let url = URL(string: urlStr) else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = 12
        req.setValue("Cyntria-iOS", forHTTPHeaderField: "User-Agent")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let root = CinePulseJsonParser.jsonObject(from: data) else { return nil }
        return parse(root)
    }

    private func parsePopup(_ o: [String: Any]?) -> PopupConfig? {
        guard let o else { return nil }
        let title = (o["title"] as? String) ?? ""
        let message = (o["message"] as? String) ?? ""
        let id = (o["id"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "\(title)_\(message)"
        let perks = (o["perks"] as? [String]) ?? []
        return PopupConfig(
            enabled: (o["enabled"] as? Bool) ?? false,
            id: id,
            title: title,
            message: message,
            buttonText: (o["buttonText"] as? String) ?? "OK",
            buttonUrl: (o["buttonUrl"] as? String) ?? "",
            perks: perks.filter { !$0.isEmpty },
            price: (o["price"] as? String) ?? "",
            showEveryHours: (o["showEveryHours"] as? Int) ?? 24,
            image: (o["image"] as? String) ?? "",
            backdrop: (o["backdrop"] as? String) ?? ""
        )
    }

    private func parse(_ root: [String: Any]) -> ConsoleConfig {
        let maint = root["maintenance"] as? [String: Any]
        return ConsoleConfig(
            premium: parsePopup(root["premium"] as? [String: Any]),
            announcement: parsePopup(root["announcement"] as? [String: Any]),
            maintenanceOn: (maint?["enabled"] as? Bool) ?? false,
            maintenanceMessage: (maint?["message"] as? String) ?? "",
            server2Url: (root["server2Url"] as? String) ?? "",
            tvPlaylistUrl: (root["tvPlaylistUrl"] as? String) ?? ""
        )
    }
}

final class LocalLibraryStore: ObservableObject {
    static let shared = LocalLibraryStore()

    @Published var watchlist: [MediaItem] = []
    @Published var history: [WatchHistoryEntry] = []
    @Published var reminders: [MediaItem] = []
    @Published var searchHistory: [String] = []
    @Published var downloads: [DownloadedVideo] = []
    @Published var activeDownloads: [ActiveDownloadTask] = []

    private let watchlistKey = "cyntria_watchlist_v1"
    private let historyKey = "cyntria_history_v1"
    private let remindersKey = "cyntria_reminders_v1"
    private let searchKey = "cyntria_search_v1"
    private let downloadsKey = "cyntria_downloads_v1"

    private init() {
        loadAll()
    }

    private func loadAll() {
        let d = UserDefaults.standard
        if let data = d.data(forKey: watchlistKey), let val = try? JSONDecoder().decode([MediaItem].self, from: data) {
            watchlist = val
        }
        if let data = d.data(forKey: historyKey), let val = try? JSONDecoder().decode([WatchHistoryEntry].self, from: data) {
            history = val
        }
        if let data = d.data(forKey: remindersKey), let val = try? JSONDecoder().decode([MediaItem].self, from: data) {
            reminders = val
        }
        if let val = d.stringArray(forKey: searchKey) {
            searchHistory = val
        }
        if let data = d.data(forKey: downloadsKey), let val = try? JSONDecoder().decode([DownloadedVideo].self, from: data) {
            downloads = val.filter { FileManager.default.fileExists(atPath: Self.downloadFileURL($0.localFileName).path) }
        }
    }

    private func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func isInWatchlist(_ item: MediaItem) -> Bool {
        watchlist.contains { $0.id == item.id || $0.title.caseInsensitiveCompare(item.title) == .orderedSame }
    }

    func toggleWatchlist(_ item: MediaItem) {
        if let idx = watchlist.firstIndex(where: { $0.id == item.id || $0.title.caseInsensitiveCompare(item.title) == .orderedSame }) {
            watchlist.remove(at: idx)
        } else {
            watchlist.insert(item, at: 0)
        }
        save(watchlist, key: watchlistKey)
    }

    func isReminded(_ item: MediaItem) -> Bool {
        reminders.contains { $0.id == item.id }
    }

    func toggleReminder(_ item: MediaItem) {
        if let idx = reminders.firstIndex(where: { $0.id == item.id }) {
            reminders.remove(at: idx)
        } else {
            reminders.insert(item, at: 0)
        }
        save(reminders, key: remindersKey)
    }

    func updateHistory(item: MediaItem, season: Int, episode: Int, positionSeconds: Double, durationSeconds: Double) {
        guard positionSeconds > 3 else { return }
        let entry = WatchHistoryEntry(
            id: item.id,
            item: item,
            season: season,
            episode: episode,
            positionSeconds: positionSeconds,
            durationSeconds: durationSeconds,
            updatedAt: Date()
        )
        history.removeAll { $0.id == item.id }
        history.insert(entry, at: 0)
        if history.count > 40 { history = Array(history.prefix(40)) }
        save(history, key: historyKey)
    }

    func removeHistory(id: String) {
        history.removeAll { $0.id == id }
        save(history, key: historyKey)
    }

    func clearHistory() {
        history.removeAll()
        save(history, key: historyKey)
    }

    func addSearchQuery(_ query: String) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return }
        searchHistory.removeAll { $0.caseInsensitiveCompare(q) == .orderedSame }
        searchHistory.insert(q, at: 0)
        if searchHistory.count > 12 { searchHistory = Array(searchHistory.prefix(12)) }
        UserDefaults.standard.set(searchHistory, forKey: searchKey)
    }

    func clearSearchHistory() {
        searchHistory.removeAll()
        UserDefaults.standard.set(searchHistory, forKey: searchKey)
    }

    static func downloadsDirectory() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("CyntriaDownloads", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func downloadFileURL(_ fileName: String) -> URL {
        downloadsDirectory().appendingPathComponent(fileName)
    }

    func startDownload(item: MediaItem, stream: StreamOption, season: Int?, episode: Int?) {
        guard let url = URL(string: stream.url) else { return }
        let taskId = "\(item.id)_\(season ?? 0)_\(episode ?? 0)_\(stream.quality)"
        if activeDownloads.contains(where: { $0.id == taskId }) { return }

        let taskObj = ActiveDownloadTask(
            id: taskId,
            title: item.title,
            posterUrl: item.posterUrl,
            quality: stream.quality,
            progress: 0,
            receivedBytes: 0,
            totalBytes: 0
        )
        activeDownloads.append(taskObj)

        var req = URLRequest(url: url)
        for (k, v) in stream.headers { req.setValue(v, forHTTPHeaderField: k) }

        Task {
            do {
                let (tempURL, resp) = try await URLSession.shared.download(for: req)
                let fileName = UUID().uuidString + ".mp4"
                let dest = Self.downloadFileURL(fileName)
                if FileManager.default.fileExists(atPath: dest.path) {
                    try? FileManager.default.removeItem(at: dest)
                }
                try FileManager.default.moveItem(at: tempURL, to: dest)
                let attrs = try? FileManager.default.attributesOfItem(atPath: dest.path)
                let size = (attrs?[.size] as? Int64) ?? max(0, resp.expectedContentLength)

                await MainActor.run {
                    self.activeDownloads.removeAll { $0.id == taskId }
                    let record = DownloadedVideo(
                        id: taskId,
                        title: item.title,
                        posterUrl: item.posterUrl,
                        quality: stream.quality,
                        localFileName: fileName,
                        fileSizeBytes: size,
                        downloadedAt: Date(),
                        season: season,
                        episode: episode
                    )
                    self.downloads.removeAll { $0.id == taskId }
                    self.downloads.insert(record, at: 0)
                    self.save(self.downloads, key: self.downloadsKey)
                }
            } catch {
                await MainActor.run {
                    self.activeDownloads.removeAll { $0.id == taskId }
                }
            }
        }
    }

    func deleteDownload(_ item: DownloadedVideo) {
        try? FileManager.default.removeItem(at: Self.downloadFileURL(item.localFileName))
        downloads.removeAll { $0.id == item.id }
        save(downloads, key: downloadsKey)
    }
}

struct SubtitleCue: Identifiable {
    let id = UUID()
    let start: TimeInterval
    let end: TimeInterval
    let text: String
}

enum SubtitleParser {
    static func loadAndParse(urlString: String) async -> [SubtitleCue] {
        guard let url = URL(string: urlString) else { return [] }
        var req = URLRequest(url: url)
        req.setValue(MovieBoxDirectClient.chromeUserAgent, forHTTPHeaderField: "User-Agent")
        req.setValue(MovieBoxDirectClient.defaultReferer, forHTTPHeaderField: "Referer")
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let content = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            return []
        }
        return parse(content)
    }

    static func parse(_ raw: String) -> [SubtitleCue] {
        let normalized = raw.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let blocks = normalized.components(separatedBy: "\n\n")
        var cues: [SubtitleCue] = []

        for block in blocks {
            let lines = block.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            guard let arrowIdx = lines.firstIndex(where: { $0.contains("-->") }) else { continue }
            let timeLine = lines[arrowIdx]
            let parts = timeLine.components(separatedBy: "-->")
            guard parts.count >= 2 else { continue }
            let start = parseTimestamp(parts[0])
            let endPart = parts[1].components(separatedBy: .whitespaces).first ?? parts[1]
            let end = parseTimestamp(endPart)
            let textLines = lines.dropFirst(arrowIdx + 1)
            let text = textLines.joined(separator: "\n")
                .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty && end > start {
                cues.append(SubtitleCue(start: start, end: end, text: text))
            }
        }
        return cues
    }

    private static func parseTimestamp(_ raw: String) -> TimeInterval {
        let clean = raw.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let parts = clean.components(separatedBy: ":")
        if parts.count == 3 {
            let h = Double(parts[0]) ?? 0
            let m = Double(parts[1]) ?? 0
            let s = Double(parts[2]) ?? 0
            return h * 3600 + m * 60 + s
        } else if parts.count == 2 {
            let m = Double(parts[0]) ?? 0
            let s = Double(parts[1]) ?? 0
            return m * 60 + s
        }
        return 0
    }
}
