package com.example.data.remote

import android.util.Log
import com.example.BuildConfig
import com.example.data.model.ApiStatusInfo
import com.example.data.model.CaptionTrack
import com.example.data.model.CategoryChip
import com.example.data.model.CommentItem
import com.example.data.model.ContentLanguage
import com.example.data.model.ContentSource
import com.example.data.model.FilterOptions
import com.example.data.model.HomeFeed
import com.example.data.model.HomeSection
import com.example.data.model.MediaDetail
import com.example.data.model.MediaItem
import com.example.data.model.CastMember
import com.example.data.model.ReelItem
import com.example.data.model.SportsMatch
import com.example.data.model.StaffDetail
import com.example.data.model.StreamOption
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.supervisorScope
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import okhttp3.ConnectionPool
import okhttp3.HttpUrl.Companion.toHttpUrl
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.io.IOException
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit

class CinePulseApiException(
    message: String,
    val isAuthMissing: Boolean = false,
    val httpCode: Int = 0
) : IOException(message)

private data class TimedCacheEntry<T>(
    val value: T,
    val expiresAtMs: Long
)

/**
 * Cinedor Hybrid Turbo Engine:
 * - Parallel async fetching across CinePulse Unified Edge Worker + Direct MovieBox 4-Host Failover
 * - 3-minute in-memory TTL cache for instant tab switches and revisits
 * - Warm HTTP/2 connection pooling for minimal latency
 */
class CinePulseApiClient(
    private val defaultApiKey: String = BuildConfig.CINEPULSE_API_KEY,
    private val movieBoxDirect: MovieBoxDirectClient = MovieBoxDirectClient()
) {
    companion object {
        private const val TAG = "CinedorHybrid"
        const val BASE_URL = "https://inepulse-edge.siamvai9474737.workers.dev"
        private const val PLACEHOLDER_KEY = "YOUR_CINEPULSE_API_KEY"
        private const val CACHE_TTL_MS = 180_000L
    }

    @Volatile
    private var runtimeApiKey: String = ""

    private val activeApiKey: String
        get() = runtimeApiKey.ifBlank { defaultApiKey }

    val isApiKeyConfigured: Boolean
        get() {
            val k = activeApiKey
            return k.isNotBlank() &&
                k != PLACEHOLDER_KEY &&
                !k.contains("paste_full_key", ignoreCase = true) &&
                !k.contains("...")
        }

    fun updateRuntimeApiKey(newKey: String) {
        val cleaned = newKey.trim()
        if (cleaned != runtimeApiKey) {
            runtimeApiKey = cleaned
            homeCache.clear()
            detailCache.clear()
            streamCache.clear()
        }
    }

    fun rotateDirectHost() {
        movieBoxDirect.rotatePreferredHost()
    }

    private val homeCache = ConcurrentHashMap<String, TimedCacheEntry<HomeFeed>>()
    private val detailCache = ConcurrentHashMap<String, TimedCacheEntry<MediaDetail>>()
    private val streamCache = ConcurrentHashMap<String, TimedCacheEntry<Pair<List<StreamOption>, List<CaptionTrack>>>>()

    private val httpClient: OkHttpClient = OkHttpClient.Builder()
        .connectionPool(ConnectionPool(12, 5, TimeUnit.MINUTES))
        .connectTimeout(5, TimeUnit.SECONDS)
        .readTimeout(9, TimeUnit.SECONDS)
        .addInterceptor { chain ->
            val request = chain.request().newBuilder()
                .header("x-api-key", activeApiKey)
                .header("Accept", "application/json")
                .build()
            chain.proceed(request)
        }
        .build()

    private fun <T> ConcurrentHashMap<String, TimedCacheEntry<T>>.getFresh(key: String): T? {
        val entry = this[key] ?: return null
        return if (System.currentTimeMillis() < entry.expiresAtMs) entry.value else {
            remove(key)
            null
        }
    }

    private fun extractServerErrorMessage(body: String): String {
        val obj = runCatching { JSONObject(body) }.getOrNull() ?: return ""
        return listOf("error", "message", "msg", "detail")
            .firstNotNullOfOrNull { key ->
                obj.optString(key).takeIf { it.isNotBlank() && !it.equals("null", ignoreCase = true) }
            }
            .orEmpty()
    }

    private suspend fun getJson(path: String, queryParams: Map<String, String> = emptyMap()): Pair<String, Long> =
        withContext(Dispatchers.IO) {
            if (!isApiKeyConfigured) {
                throw CinePulseApiException(
                    message = "API key not configured. Add CINEPULSE_API_KEY in AI Studio Secrets.",
                    isAuthMissing = true,
                    httpCode = 401
                )
            }

            val urlBuilder = (BASE_URL + path).toHttpUrl().newBuilder()
            queryParams.forEach { (k, v) ->
                if (v.isNotBlank()) urlBuilder.addQueryParameter(k, v)
            }
            val request = Request.Builder().url(urlBuilder.build()).get().build()
            val start = System.currentTimeMillis()
            httpClient.newCall(request).execute().use { response ->
                val latency = System.currentTimeMillis() - start
                val body = response.body?.string().orEmpty()
                if (!response.isSuccessful) {
                    val authError = response.code == 401 || response.code == 403
                    val serverDetail = extractServerErrorMessage(body)
                    throw CinePulseApiException(
                        message = when {
                            authError -> "Authentication failed (HTTP ${response.code}). Verify CINEPULSE_API_KEY in AI Studio Secrets."
                            serverDetail.isNotBlank() -> "$serverDetail (HTTP ${response.code})"
                            else -> "Cinedor API returned HTTP ${response.code}"
                        },
                        isAuthMissing = authError,
                        httpCode = response.code
                    )
                }
                body to latency
            }
        }

    suspend fun getHome(
        source: ContentSource,
        language: ContentLanguage,
        safeMode: Boolean,
        forceRefresh: Boolean = false
    ): HomeFeed = withContext(Dispatchers.Default) {
        val cacheKey = "moviebox:${language.code}:$safeMode"
        if (!forceRefresh) {
            homeCache.getFresh(cacheKey)?.let { return@withContext it }
        }
        val feed = movieBoxDirect.getHome(language.code, safeMode)
        if (feed.banners.isNotEmpty() || feed.sections.isNotEmpty() || feed.trendingItems.isNotEmpty()) {
            homeCache[cacheKey] = TimedCacheEntry(feed, System.currentTimeMillis() + CACHE_TTL_MS)
        }
        feed
    }

    suspend fun getTrending(source: ContentSource, safeMode: Boolean, lang: String = "en"): List<MediaItem> =
        movieBoxDirect.getTrending(1, lang, safeMode)

    suspend fun getRanking(source: ContentSource, safeMode: Boolean, lang: String = "en"): List<MediaItem> =
        movieBoxDirect.getRanking(1, lang, safeMode)

    suspend fun getUpdates24h(source: ContentSource, safeMode: Boolean): List<MediaItem> =
        emptyList()

    suspend fun getUpcoming(source: ContentSource, safeMode: Boolean, lang: String = "en"): List<MediaItem> =
        movieBoxDirect.getUpcoming(1, lang, safeMode)

    suspend fun getSportsMatches(): List<SportsMatch> =
        runCatching { movieBoxDirect.getSportsMatches() }.getOrDefault(emptyList())

    suspend fun getReels(page: Int, safeMode: Boolean, lang: String = "en"): List<ReelItem> =
        movieBoxDirect.getReels(page, lang, safeMode)

    suspend fun getCategories(safeMode: Boolean): List<CategoryChip> = emptyList()

    suspend fun getCatalog(category: String, page: Int, source: ContentSource, safeMode: Boolean): List<MediaItem> =
        movieBoxDirect.filter(category, "", "", page, "en", safeMode)

    suspend fun getPlatformCatalog(platform: String, page: Int, safeMode: Boolean, lang: String = "en"): List<MediaItem> =
        movieBoxDirect.getPlatformCatalog(platform, page, lang, safeMode)

    suspend fun filterCatalog(
        source: ContentSource,
        category: String,
        genre: String,
        year: String,
        page: Int,
        safeMode: Boolean,
        lang: String = "en",
        country: String = ""
    ): List<MediaItem> =
        movieBoxDirect.filter(category, genre, year, page, lang, safeMode, country)

    suspend fun getFilterOptions(safeMode: Boolean, lang: String = "en"): FilterOptions =
        movieBoxDirect.getFilterOptions(lang, safeMode)

    suspend fun search(query: String, page: Int, source: ContentSource, safeMode: Boolean, lang: String = "en"): List<MediaItem> {
        val cleanQuery = query.trim()
        val mb = runCatching { movieBoxDirect.search(cleanQuery, page, lang, safeMode) }.getOrDefault(emptyList())
        return rankByQuery(cleanQuery, mb)
    }

    /**
     * Puts titles that really match the search first (exact name, then starts with, then contains
     * every word); everything else keeps its order after them. Stable, so servers stay mixed.
     */
    private fun rankByQuery(query: String, items: List<MediaItem>): List<MediaItem> {
        fun norm(t: String) = t.lowercase().replace(Regex("[^a-z0-9\\u0980-\\u09ff ]"), " ").replace(Regex("\\s+"), " ").trim()
        val q = norm(query)
        if (q.isBlank()) return items
        val words = q.split(' ').filter { it.isNotBlank() }
        fun score(it: MediaItem): Int {
            val t = norm(it.title.substringBefore(" ("))
            val full = norm(it.title)
            return when {
                t == q -> 0
                t.startsWith(q) || full.startsWith(q) -> 1
                words.all { w -> full.contains(w) } -> 2
                else -> 3
            }
        }
        return items.distinctBy { "${it.source.lowercase()}:${it.id.ifBlank { it.title.lowercase() }}" }
            .withIndex().sortedWith(compareBy({ score(it.value) }, { it.index })).map { it.value }
    }

    /**
     * Titles for the PIN-locked 18+ section. The rest of the app always hides these. Several
     * searches run together; results from the clearly-adult searches are all kept, the others
     * only when the title itself is marked as adult. Results are mixed so one search doesn't fill
     * the page.
     */
    suspend fun adultCatalog(page: Int, lang: String = "en"): List<MediaItem> = supervisorScope {
        val strong = listOf(
            "ullu", "kooku", "primeflix", "erotic", "hot web series", "18+", "uncut web series", "hotshots",
            "primeshots", "hunters", "rabbit movies", "besharams", "cineprime", "nuefliks", "voovi",
            "tadka prime", "triflicks", "atrangii", "bigshots", "neonx", "moodx", "jalva", "yessma",
            "altbalaji hot", "fliz movies", "kangan", "uncut", "erotica"
        )
        val broad = listOf("adult", "sensual", "seduction", "unrated", "bold web series", "romance 18", "affair", "desire")
        val lists = (strong.map { it to true } + broad.map { it to false }).map { (q, keepAll) ->
            async {
                val found = runCatching { movieBoxDirect.search(q, page, lang, false) }.getOrDefault(emptyList())
                if (keepAll) found
                else found.filter { !CinePulseJsonParser.isSafeText(it.title + " " + it.genres.joinToString(" ")) }
            }
        }.map { it.await() }
        val s2 = if (page == 1 && Server2Client.enabled) {
            listOf("18+", "uncut", "ullu", "hot").map { q -> async { runCatching { Server2Client.search(q) }.getOrDefault(emptyList()) } }
                .map { it.await() }
        } else emptyList()
        val all = lists + s2
        val out = LinkedHashMap<String, MediaItem>()
        val longest = all.maxOfOrNull { it.size } ?: 0
        for (i in 0 until longest) all.forEach { l -> l.getOrNull(i)?.let { out.putIfAbsent(it.source + it.id, it) } }
        out.values.toList()
    }

    suspend fun suggest(query: String, source: ContentSource, safeMode: Boolean, lang: String = "en"): List<String> {
        if (source == ContentSource.MOVIEBOX || !isApiKeyConfigured) {
            return movieBoxDirect.suggest(query, lang, safeMode)
        }
        return runCatching {
            val (body, _) = getJson("/api/v1/suggest", mapOf("q" to query, "source" to source.apiValue))
            CinePulseJsonParser.parseSuggestions(body, safeMode)
        }.getOrElse {
            movieBoxDirect.suggest(query, lang, safeMode)
        }
    }

    suspend fun getHotSearch(safeMode: Boolean, lang: String = "en"): List<String> {
        if (!isApiKeyConfigured) {
            return movieBoxDirect.getHotSearch(lang, safeMode)
        }
        return runCatching {
            val (body, _) = getJson("/api/v1/hot-search")
            val list = CinePulseJsonParser.parseSuggestions(body, safeMode)
            list.ifEmpty { movieBoxDirect.getHotSearch(lang, safeMode) }
        }.getOrElse {
            movieBoxDirect.getHotSearch(lang, safeMode)
        }
    }

    suspend fun getDetails(item: MediaItem, safeMode: Boolean, lang: String = "en"): MediaDetail =
        withContext(Dispatchers.Default) {
            val cacheKey = "moviebox:${item.id}:${item.title}:$lang"
            detailCache.getFresh(cacheKey)?.let { return@withContext it }

            val hasNumericId = item.id.isNotBlank() && item.id.all(Char::isDigit)
            val resolved = if (hasNumericId) {
                runCatching { movieBoxDirect.getDetails(item, lang, safeMode) }.getOrNull()
            } else {
                val found = runCatching {
                    movieBoxDirect.search(MovieBoxDirectClient.cleanSearchTitle(item.title), 1, lang, safeMode)
                        .firstOrNull { it.id.all(Char::isDigit) }
                }.getOrNull()
                if (found != null) runCatching { movieBoxDirect.getDetails(found, lang, safeMode) }.getOrNull()
                else null
            } ?: MediaDetail(item = item)

            detailCache[cacheKey] = TimedCacheEntry(resolved, System.currentTimeMillis() + CACHE_TTL_MS)
            resolved
        }

    /**
     * Pure MovieBox Direct Stream Resolver (100% matching Cyntria website engine):
     * - 3-minute in-memory stream cache for instant 0ms episode revisits
     * - Direct /subject/play + /subject/download from MovieBox hosts with full Chrome headers
     */
    suspend fun getStreams(
        item: MediaItem,
        isMovie: Boolean,
        season: Int,
        episode: Int,
        lang: String = "en",
        forceRefresh: Boolean = false
    ): Pair<List<StreamOption>, List<CaptionTrack>> = withContext(Dispatchers.Default) {
        val effectiveSe = if (isMovie) 0 else season.coerceAtLeast(1)
        val effectiveEp = if (isMovie) 0 else episode.coerceAtLeast(1)
        val hasDirectId = item.id.isNotBlank() && item.id.all(Char::isDigit)

        val streamCacheKey = "moviebox:${item.id}:${item.title}:$effectiveSe:$effectiveEp:$lang"
        if (!forceRefresh) {
            streamCache.getFresh(streamCacheKey)?.let { return@withContext it }
        }

        val collectedStreams = mutableListOf<StreamOption>()
        val collectedCaptions = mutableListOf<CaptionTrack>()

        if (hasDirectId) {
            val primary = runCatching {
                movieBoxDirect.getStreams(item.id, item.detailPath, effectiveSe, effectiveEp, lang)
            }.getOrNull()
            if (primary != null) {
                collectedStreams.addAll(primary.first)
                collectedCaptions.addAll(primary.second)
            }
            if (collectedStreams.isEmpty() && (effectiveSe == 0 || (effectiveSe == 1 && effectiveEp == 1))) {
                val altSe = if (effectiveSe == 0) 1 else 0
                val altEp = if (effectiveEp == 0) 1 else 0
                runCatching {
                    movieBoxDirect.getStreams(item.id, item.detailPath, altSe, altEp, lang)
                }.getOrNull()?.let { alt ->
                    collectedStreams.addAll(alt.first)
                    collectedCaptions.addAll(alt.second)
                }
            }
        }

        if (collectedStreams.isEmpty()) {
            val cleanTitle = MovieBoxDirectClient.cleanSearchTitle(item.title)
            if (cleanTitle.length >= 2) {
                val matched = runCatching {
                    movieBoxDirect.search(cleanTitle, 1, lang, safeMode = true)
                }.getOrDefault(emptyList())
                    .firstOrNull { it.id.all(Char::isDigit) && it.id != item.id }
                if (matched != null) {
                    runCatching {
                        movieBoxDirect.getStreams(matched.id, matched.detailPath, effectiveSe, effectiveEp, lang)
                    }.getOrNull()?.let { fallbackPlay ->
                        collectedStreams.addAll(fallbackPlay.first)
                        collectedCaptions.addAll(fallbackPlay.second)
                    }
                }
            }
        }

        fun fastStartScore(option: StreamOption): Int {
            val res = Regex("(\\d{3,4})").find(option.quality)?.groupValues?.getOrNull(1)?.toIntOrNull() ?: 720
            val qualityScore = when {
                res in 700..760 -> 400
                res >= 1000 -> 350
                res in 460..560 -> 280
                res in 300..400 -> 200
                else -> 300
            }
            val cdnBonus = if (option.url.contains("hakunaymatata", ignoreCase = true)) 120 else 80
            return qualityScore + cdnBonus
        }

        val rankedStreams = collectedStreams
            .distinctBy { it.url }
            .sortedByDescending { fastStartScore(it) }
        val dedupedCaptions = collectedCaptions.distinctBy { it.url }

        val result = rankedStreams to dedupedCaptions
        if (rankedStreams.isNotEmpty()) {
            streamCache[streamCacheKey] = TimedCacheEntry(result, System.currentTimeMillis() + CACHE_TTL_MS)
        }
        result
    }

    suspend fun getCaptions(subjectId: String, streamId: String, detailPath: String = "movie"): List<CaptionTrack> {
        val direct = runCatching { movieBoxDirect.getCaptions(subjectId, streamId, detailPath) }
            .getOrDefault(emptyList())
        if (direct.isNotEmpty()) return direct
        if (!isApiKeyConfigured) return emptyList()
        val (body, _) = getJson(
            "/api/v1/captions",
            mapOf("subjectId" to subjectId, "streamId" to streamId)
        )
        return CinePulseJsonParser.parseCaptions(body)
    }

    suspend fun getRelated(subjectId: String, safeMode: Boolean): List<MediaItem> {
        if (subjectId.all(Char::isDigit)) {
            val direct = runCatching { movieBoxDirect.getRelated(subjectId, safeMode) }.getOrDefault(emptyList())
            if (direct.isNotEmpty()) return direct
        }
        if (!isApiKeyConfigured) return emptyList()
        val (body, _) = getJson("/api/v1/related", mapOf("subjectId" to subjectId))
        return CinePulseJsonParser.parseMediaList(body, safeMode)
    }

    suspend fun getComments(subjectId: String): List<CommentItem> {
        if (subjectId.all(Char::isDigit)) {
            val direct = runCatching { movieBoxDirect.getComments(subjectId) }.getOrDefault(emptyList())
            if (direct.isNotEmpty()) return direct
        }
        if (!isApiKeyConfigured) return emptyList()
        val (body, _) = getJson("/api/v1/comments", mapOf("subjectId" to subjectId))
        return CinePulseJsonParser.parseComments(body)
    }

    suspend fun getStaffDetail(member: CastMember, safeMode: Boolean): StaffDetail {
        val hasDirectStaffId = member.id.isNotBlank() && !member.id.startsWith("cast_")
        if (hasDirectStaffId && member.id.all(Char::isDigit)) {
            val directStaff = runCatching { movieBoxDirect.getStaffDetail(member, safeMode) }.getOrNull()
            if (directStaff != null && (directStaff.works.isNotEmpty() || directStaff.bio.isNotBlank())) {
                return directStaff
            }
        }
        if (isApiKeyConfigured && hasDirectStaffId) {
            val workerStaff = runCatching {
                val (body, _) = getJson("/api/v1/staff", mapOf("staffId" to member.id))
                CinePulseJsonParser.parseStaffDetail(body, member, safeMode)
            }.getOrNull()
            if (workerStaff != null && (workerStaff.works.isNotEmpty() || workerStaff.bio.isNotBlank())) {
                return workerStaff
            }
        }
        val works = runCatching {
            search(member.name, 1, ContentSource.ALL, safeMode)
        }.getOrDefault(emptyList())
        return StaffDetail(member = member, works = works)
    }

    suspend fun getStatus(): ApiStatusInfo {
        val workerStatus = if (isApiKeyConfigured) {
            runCatching {
                val (body, latency) = getJson("/api/v1/status")
                val status = CinePulseJsonParser.parseStatus(body, latency)
                status.copy(statusText = "CinePulse Edge • ${status.statusText}")
            }.getOrNull()
        } else {
            null
        }
        return workerStatus ?: movieBoxDirect.ping()
    }
}
