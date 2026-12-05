package com.example.ui.screens

import com.example.ui.components.glassBubble
import com.example.ui.components.glassAccent
import dev.chrisbanes.haze.hazeSource
import com.example.ui.components.liquidGlass
import com.example.ui.components.glassBackground
import coil.imageLoader
import coil.request.ImageRequest
import coil.request.CachePolicy
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
import androidx.compose.material3.pulltorefresh.PullToRefreshDefaults
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.ui.platform.LocalContext
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.statusBars
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import com.example.ui.theme.ShimmerBase
import com.example.ui.theme.ChipBorder
import com.example.ui.theme.ChipBg
import com.example.ui.theme.CinetorBlush
import com.example.ui.theme.CinetorRed
import com.example.ui.theme.ObsidianBorder
import com.example.ui.theme.OnAccent
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.activity.compose.BackHandler
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Bookmark
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.R
import com.example.data.local.UpcomingReminder
import com.example.data.local.UserPreferences
import com.example.data.local.WatchHistoryItem
import com.example.data.local.WatchlistItem
import com.example.data.local.sanitizeLocalDocId
import com.example.data.model.ContentSource
import com.example.data.model.HomeFeed
import com.example.data.model.MediaCategoryType
import com.example.data.model.MediaItem
import com.example.data.model.SportsMatch
import com.example.ui.components.ApiErrorOrKeyCard
import com.example.ui.components.CategoryBannerChip
import com.example.ui.components.ContinueWatchingCard
import com.example.ui.components.HeroBannerCarousel
import com.example.ui.components.PosterCard
import com.example.ui.components.SectionHeaderRow
import com.example.ui.components.ShimmerPosterRow
import com.example.ui.components.SportsMatchCard
import com.example.ui.components.UpcomingReleaseCard
import com.example.ui.theme.CinedorGradientColors
import com.example.ui.theme.CinedorMagenta
import com.example.ui.theme.CinedorPink
import com.example.ui.theme.CinedorViolet
import com.example.ui.theme.ObsidianBackground
import com.example.ui.theme.ObsidianCard
import com.example.ui.theme.ObsidianSurface
import com.example.ui.theme.ObsidianSurfaceVariant
import com.example.ui.theme.TextPrimary
import com.example.ui.theme.TextMuted
import com.example.ui.theme.TextSecondary
import com.example.ui.viewmodel.HomeUiState
import com.example.ui.viewmodel.UiState
import kotlinx.coroutines.delay

private val CategoryQuickGenres = listOf("All", "Action", "Comedy", "Drama", "Fantasy", "Horror", "Romance", "Sci-Fi", "Thriller")
private val HomeBrowseCategories = listOf("All", "Movies", "Series", "Anime", "Dramas", "Hindi Dubbed", "Bangla Dubbed")
private val MovieSubTabs = listOf("Cinema", "Top Rated", "Bangla & Bengali", "Bollywood & Hindi")

@OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
@Composable
fun HomeScreen(
    homeState: HomeUiState,
    preferences: UserPreferences,
    watchlist: List<WatchlistItem>,
    history: List<WatchHistoryItem>,
    reminders: List<UpcomingReminder>,
    onSelectTab: (String) -> Unit,
    onCycleSource: (ContentSource) -> Unit,
    onOpenSearch: () -> Unit,
    onOpenMedia: (MediaItem) -> Unit,
    onResumeHistory: (WatchHistoryItem) -> Unit,
    onToggleWatchlist: (MediaItem) -> Unit,
    onRemoveHistory: (String) -> Unit = {},
    onToggleReminder: (MediaItem) -> Unit,
    onSportsClick: (SportsMatch) -> Unit,
    onRetry: () -> Unit,
    onLoadMoreCategory: () -> Unit = {},
    modifier: Modifier = Modifier,
    onOpenWatchlist: () -> Unit = {},
    onOpenShorts: () -> Unit = {},
    onOpenLiveTv: () -> Unit = {}
) {
    val watchlistIds = watchlist.map { it.contentId }.toSet() + watchlist.map { it.id }.toSet()
    val reminderIds = reminders.map { it.contentId }.toSet() + reminders.map { it.id }.toSet()

    val listState = rememberLazyListState()
    val isScrolled by remember {
        derivedStateOf { listState.firstVisibleItemIndex > 0 || listState.firstVisibleItemScrollOffset > 80 }
    }

    var selectedMovieSubTab by remember { mutableStateOf("Cinema") }
    var selectedQuickGenre by remember(homeState.selectedTab) { mutableStateOf("All") }
    var openedSection by remember { mutableStateOf<Pair<String, List<MediaItem>>?>(null) }

    BackHandler(enabled = openedSection != null || homeState.selectedTab != "All") {
        if (openedSection != null) {
            openedSection = null
        } else {
            onSelectTab("All")
        }
    }

    // MovieBox animated rotating search ticker titles
    val tickerTitles = remember(homeState.feedState) {
        val feed = (homeState.feedState as? UiState.Success)?.data
        val titles = (feed?.trendingItems.orEmpty() + feed?.banners.orEmpty())
            .map { it.title }
            .distinct()
            .take(10)
        titles.ifEmpty { listOf("Solo Leveling", "Squid Game", "Demon Slayer", "Avengers: Infinity War") }
    }
    var tickerIndex by remember { mutableIntStateOf(0) }
    LaunchedEffect(tickerTitles) {
        while (true) {
            delay(3400)
            tickerIndex = (tickerIndex + 1) % tickerTitles.size
        }
    }

    val isFullHomeWithHero = homeState.selectedTab == "All" &&
        (homeState.feedState as? UiState.Success)?.data?.banners?.isNotEmpty() == true

    val successFeed = (homeState.feedState as? UiState.Success)?.data
    val allPool = remember(successFeed) {
        if (successFeed == null) {
            emptyList()
        } else {
            (successFeed.trendingItems + successFeed.sections.flatMap { it.items }).distinctBy { it.id }
        }
    }
    // Warm the image disk cache with the first posters so rows appear instantly while scrolling.
    val prefetchContext = LocalContext.current
    LaunchedEffect(successFeed) {
        val feed = successFeed ?: return@LaunchedEffect
        // Banners first (big images), then every row's first posters.
        val bannerUrls = (feed.trendingItems.take(8) + feed.banners.take(8))
            .mapNotNull { it.posterUrl.ifBlank { it.backdropUrl }.ifBlank { null } }
            .map { it to 720 }
        val posterUrls = (feed.trendingItems.take(25) + feed.sections.flatMap { it.items.take(14) })
            .mapNotNull { it.posterUrl.ifBlank { it.backdropUrl }.ifBlank { null } }
            .map { it to 360 }
        val loader = prefetchContext.imageLoader
        (bannerUrls + posterUrls).distinct().take(160).forEach { (raw, w) ->
            val thumb = com.example.ui.components.posterThumbUrl(raw, w)
            val key = com.example.ui.components.posterCacheKey(thumb, w)
            loader.enqueue(
                ImageRequest.Builder(prefetchContext)
                    .data(thumb)
                    .diskCacheKey(key)
                    .memoryCacheKey(key)
                    .build()
            )
        }
    }

    val trendingMovies = remember(allPool, selectedMovieSubTab) {
        val moviesOnly = allPool.filter { it.mediaType == MediaCategoryType.MOVIE }.ifEmpty { allPool }
        when (selectedMovieSubTab) {
            "Bangla & Bengali" -> moviesOnly.filter {
                it.title.contains("bengali", true) ||
                    it.title.contains("bangla", true) ||
                    it.languageBadge.contains("ben", true)
            }.ifEmpty { moviesOnly.drop(3) }
            "Bollywood & Hindi" -> moviesOnly.filter {
                it.title.contains("hindi", true) ||
                    it.languageBadge.contains("hindi", true) ||
                    it.country.contains("india", true)
            }.ifEmpty { moviesOnly.drop(6) }
            "Top Rated" -> moviesOnly.sortedByDescending { it.rating.toDoubleOrNull() ?: 0.0 }
            else -> moviesOnly
        }.take(14)
    }

    // The sticky header blurs the posters scrolling under it (Liquid Glass).
    val homeHaze = remember { dev.chrisbanes.haze.HazeState() }
    Box(
        modifier = modifier
            .fillMaxSize()
            .glassBackground()
    ) {
        var pullRefreshing by remember { mutableStateOf(false) }
        LaunchedEffect(homeState.feedState) { pullRefreshing = false }
        LaunchedEffect(pullRefreshing) {
            if (pullRefreshing) {
                delay(8000)
                pullRefreshing = false
            }
        }
        val pullState = rememberPullToRefreshState()
        val headerOffset = WindowInsets.statusBars.asPaddingValues().calculateTopPadding() + 64.dp
        PullToRefreshBox(
            isRefreshing = pullRefreshing,
            onRefresh = {
                pullRefreshing = true
                onRetry()
            },
            state = pullState,
            indicator = {
                // Show the spinner just below the sticky header so it is visible.
                PullToRefreshDefaults.Indicator(
                    state = pullState,
                    isRefreshing = pullRefreshing,
                    color = CinetorRed,
                    modifier = Modifier
                        .align(Alignment.TopCenter)
                        .padding(top = headerOffset)
                )
            },
            modifier = Modifier.fillMaxSize().hazeSource(homeHaze)
        ) {
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(
                top = WindowInsets.statusBars.asPaddingValues().calculateTopPadding() + 62.dp,
                bottom = 110.dp
            )
        ) {
            when (val feedState = homeState.feedState) {
                is UiState.Loading -> {
                    item(key = "loading_hero") {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(300.dp)
                                .padding(horizontal = 48.dp)
                                .clip(RoundedCornerShape(28.dp))
                                .background(
                                    Brush.verticalGradient(listOf(ShimmerBase, ShimmerBase.copy(alpha = 0.6f)))
                                )
                        )
                        Spacer(modifier = Modifier.height(20.dp))
                        ShimmerPosterRow()
                        Spacer(modifier = Modifier.height(20.dp))
                        ShimmerPosterRow()
                    }
                }

                is UiState.Error -> {
                    item(key = "home_error") {
                        Spacer(modifier = Modifier.height(12.dp))
                        ApiErrorOrKeyCard(
                            message = feedState.message,
                            isApiKeyMissing = feedState.isApiKeyMissing,
                            onRetry = onRetry
                        )
                    }
                    if (history.isNotEmpty()) {
                        item(key = "continue_watching_fallback") {
                            ContinueWatchingSection(history = history, onResumeHistory = onResumeHistory, onRemoveHistory = onRemoveHistory)
                        }
                    }
                }

                is UiState.Success -> {
                    val feed: HomeFeed = feedState.data

                    when (homeState.selectedTab) {
                        "Live Sports" -> {
                            item(key = "sports_only_header") {
                                SectionHeaderRow(title = "Live")
                                Spacer(modifier = Modifier.height(10.dp))
                            }
                            if (feed.sportsMatches.isEmpty()) {
                                item(key = "sports_empty") {
                                    Text(
                                        text = "No live matches scheduled right now. Check back soon.",
                                        style = MaterialTheme.typography.bodyMedium,
                                        color = TextSecondary,
                                        modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp)
                                    )
                                }
                            } else {
                                items(feed.sportsMatches.distinctBy { it.id }, key = { it.id }) { match ->
                                    SportsMatchCard(
                                        match = match,
                                        onClick = { onSportsClick(match) },
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .padding(horizontal = 12.dp, vertical = 6.dp)
                                    )
                                }
                            }
                        }

                        "Upcoming" -> {
                            item(key = "upcoming_only_header") {
                                SectionHeaderRow(title = "Coming Soon")
                                Spacer(modifier = Modifier.height(10.dp))
                            }
                            item(key = "upcoming_grid_rows") {
                                val upcomingList = feed.upcomingItems.ifEmpty { homeState.filteredItems }
                                if (upcomingList.isEmpty()) {
                                    Box(
                                        modifier = Modifier.fillMaxWidth().padding(vertical = 60.dp),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        if (homeState.isCategoryLoading) {
                                            CircularProgressIndicator(color = CinetorRed, strokeWidth = 2.5.dp, modifier = Modifier.size(30.dp))
                                        } else {
                                            Text("Nothing announced yet — check back soon", color = TextMuted, style = MaterialTheme.typography.bodyMedium)
                                        }
                                    }
                                }
                                val chunked = upcomingList.chunked(3)
                                Column(
                                    modifier = Modifier.padding(horizontal = 12.dp),
                                    verticalArrangement = Arrangement.spacedBy(10.dp)
                                ) {
                                    chunked.forEach { rowItems ->
                                        Row(
                                            modifier = Modifier.fillMaxWidth(),
                                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                                        ) {
                                            rowItems.forEach { item ->
                                                val docId = sanitizeLocalDocId(item.id, item.title)
                                                UpcomingReleaseCard(
                                                    item = item,
                                                    isReminded = reminderIds.contains(item.id) || reminderIds.contains(docId),
                                                    onToggleReminder = { onToggleReminder(item) },
                                                    onClick = { onOpenMedia(item) },
                                                    modifier = Modifier.weight(1f)
                                                )
                                            }
                                            repeat(3 - rowItems.size) {
                                                Spacer(modifier = Modifier.weight(1f))
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        "Movies", "Series", "Anime", "Dramas", "Hindi Dubbed", "Bangla Dubbed" -> {
                            item(key = "filtered_header") {
                                val catHeading = when (homeState.selectedTab) {
                                    "Anime" -> "Anime Universe"
                                    "Series" -> "TV Series"
                                    else -> homeState.selectedTab
                                }
                                SectionHeaderRow(
                                    title = catHeading,
                                    actionLabel = "Back",
                                    onActionClick = { onSelectTab("All") }
                                )
                                Spacer(modifier = Modifier.height(8.dp))
                                MovieBoxSubFilterRow(
                                    tabs = CategoryQuickGenres,
                                    selected = selectedQuickGenre,
                                    onSelect = { selectedQuickGenre = it }
                                )
                                Spacer(modifier = Modifier.height(10.dp))
                            }
                            if (homeState.isCategoryLoading) {
                                item(key = "cat_shimmer") {
                                    ShimmerPosterRow()
                                    Spacer(modifier = Modifier.height(12.dp))
                                    ShimmerPosterRow()
                                }
                            } else {
                                val baseList = homeState.filteredItems.ifEmpty {
                                    if (homeState.selectedTab == "Anime") {
                                        allPool.filter {
                                            it.mediaType == MediaCategoryType.ANIME ||
                                                it.genres.any { g -> g.contains("anim", true) } ||
                                                it.country.contains("japan", true)
                                        }.take(24)
                                    } else {
                                        feed.sections.flatMap { it.items }.distinctBy { it.id }.take(24)
                                    }
                                }
                                val list = if (selectedQuickGenre == "All") baseList
                                else baseList.filter { m ->
                                    m.genres.any { g -> g.contains(selectedQuickGenre, ignoreCase = true) } ||
                                        m.title.contains(selectedQuickGenre, ignoreCase = true)
                                }
                                if (list.isEmpty()) {
                                    item(key = "cat_genre_empty") {
                                        Text(
                                            text = "No ${homeState.selectedTab} titles matched \"$selectedQuickGenre\" yet — scroll or try All.",
                                            color = TextSecondary,
                                            style = MaterialTheme.typography.bodyMedium,
                                            modifier = Modifier.padding(horizontal = 16.dp, vertical = 20.dp)
                                        )
                                    }
                                }
                                items(list.chunked(3)) { rowItems ->
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .padding(horizontal = 12.dp, vertical = 5.dp),
                                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                                    ) {
                                        rowItems.forEach { media ->
                                            PosterCard(
                                                item = media,
                                                onClick = { onOpenMedia(media) },
                                                modifier = Modifier.weight(1f)
                                            )
                                        }
                                        repeat(3 - rowItems.size) {
                                            Spacer(modifier = Modifier.weight(1f))
                                        }
                                    }
                                }
                                // Endless scroll: reaching the bottom loads the next page
                                if (homeState.filteredItems.isNotEmpty()) {
                                    item(key = "cat_more_" + homeState.categoryPage) {
                                        LaunchedEffect(homeState.categoryPage, homeState.selectedTab) { onLoadMoreCategory() }
                                        Box(Modifier.fillMaxWidth().padding(20.dp), contentAlignment = Alignment.Center) {
                                            if (homeState.categoryEnd) {
                                                Text("You've seen everything here", color = TextMuted, style = MaterialTheme.typography.labelMedium)
                                            } else {
                                                CircularProgressIndicator(color = CinetorRed, strokeWidth = 2.dp, modifier = Modifier.size(24.dp))
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        else -> {
                            val activeSection = openedSection
                            if (activeSection != null) {
                                val (secTitle, secItems) = activeSection
                                item(key = "section_detail_header") {
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .padding(horizontal = 8.dp, vertical = 4.dp),
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        androidx.compose.material3.IconButton(onClick = { openedSection = null }) {
                                            Icon(
                                                imageVector = Icons.AutoMirrored.Rounded.ArrowBack,
                                                contentDescription = "Back",
                                                tint = TextPrimary
                                            )
                                        }
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(
                                                text = secTitle,
                                                style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
                                                color = TextPrimary,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis
                                            )
                                            Text(
                                                text = "${secItems.size} titles",
                                                style = MaterialTheme.typography.labelMedium,
                                                color = TextSecondary
                                            )
                                        }
                                    }
                                    Spacer(modifier = Modifier.height(8.dp))
                                }
                                items(secItems.chunked(3)) { rowItems ->
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .padding(horizontal = 12.dp, vertical = 5.dp),
                                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                                    ) {
                                        rowItems.forEach { media ->
                                            PosterCard(
                                                item = media,
                                                onClick = { onOpenMedia(media) },
                                                modifier = Modifier.weight(1f)
                                            )
                                        }
                                        repeat(3 - rowItems.size) { Spacer(modifier = Modifier.weight(1f)) }
                                    }
                                }
                            } else {
                            // 1. Hero Banner Slider
                            val hasHeroBanners = feed.banners.isNotEmpty() || feed.trendingItems.isNotEmpty()
                            if (hasHeroBanners) {
                                item(key = "hero_banner") {
                                    val heroBanners = remember(feed) {
                                        (feed.banners.ifEmpty { feed.trendingItems })
                                            .filter { it.posterUrl.isNotBlank() || it.backdropUrl.isNotBlank() }
                                            .distinctBy { it.id }
                                            .take(6)
                                    }
                                    if (heroBanners.isNotEmpty()) {
                                        HeroBannerCarousel(
                                            banners = heroBanners,
                                            watchlistIds = watchlistIds,
                                            onPlayClick = onOpenMedia,
                                            onToggleWatchlist = onToggleWatchlist
                                        )
                                        Spacer(modifier = Modifier.height(12.dp))
                                    }
                                }
                            } else {
                                item(key = "top_spacer") {
                                    Spacer(modifier = Modifier.height(8.dp))
                                }
                            }

                            // 1b. Category Filter Strip on Home
                            item(key = "home_categories_bar") {
                                MovieBoxSubFilterRow(
                                    tabs = HomeBrowseCategories,
                                    selected = homeState.selectedTab,
                                    onSelect = { tab ->
                                        openedSection = null
                                        onSelectTab(tab)
                                    }
                                )
                                Spacer(modifier = Modifier.height(14.dp))
                            }

                            // 2. Continue Watching (appears automatically once user plays anything)
                            if (history.isNotEmpty()) {
                                item(key = "continue_watching") {
                                    ContinueWatchingSection(history = history, onResumeHistory = onResumeHistory, onRemoveHistory = onRemoveHistory)
                                    Spacer(modifier = Modifier.height(18.dp))
                                }
                            }

                            // 3. Curated Spotlight
                            if (trendingMovies.isNotEmpty()) {
                                item(key = "trending_movies_ranked") {
                                    val fullSpotlight = remember(allPool, selectedMovieSubTab) {
                                        val moviesOnly = allPool.filter { it.mediaType == MediaCategoryType.MOVIE }.ifEmpty { allPool }
                                        when (selectedMovieSubTab) {
                                            "Bangla & Bengali" -> moviesOnly.filter {
                                                it.title.contains("bengali", true) || it.title.contains("bangla", true) || it.languageBadge.contains("ben", true)
                                            }.ifEmpty { moviesOnly }
                                            "Bollywood & Hindi" -> moviesOnly.filter {
                                                it.title.contains("hindi", true) || it.languageBadge.contains("hindi", true) || it.country.contains("india", true)
                                            }.ifEmpty { moviesOnly }
                                            "Top Rated" -> moviesOnly.sortedByDescending { it.rating.toDoubleOrNull() ?: 0.0 }
                                            else -> moviesOnly
                                        }
                                    }
                                    SectionHeaderRow(
                                        title = "Curated Spotlight",
                                        actionLabel = "See All",
                                        onActionClick = {
                                            when (selectedMovieSubTab) {
                                                "Bangla & Bengali" -> onSelectTab("Bangla Dubbed")
                                                "Bollywood & Hindi" -> onSelectTab("Hindi Dubbed")
                                                else -> openedSection = "Curated Spotlight · $selectedMovieSubTab" to fullSpotlight
                                            }
                                        }
                                    )
                                    Spacer(modifier = Modifier.height(8.dp))
                                    MovieBoxSubFilterRow(
                                        tabs = MovieSubTabs,
                                        selected = selectedMovieSubTab,
                                        onSelect = { selectedMovieSubTab = it }
                                    )
                                    Spacer(modifier = Modifier.height(10.dp))
                                    LazyRow(
                                        contentPadding = PaddingValues(horizontal = 12.dp),
                                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                                    ) {
                                        itemsIndexed(
                                            trendingMovies,
                                            key = { idx, item -> "tm_${selectedMovieSubTab}_${item.id}_$idx" }
                                        ) { idx, item ->
                                            PosterCard(
                                                item = item,
                                                rankNumber = if (selectedMovieSubTab == "Top Rated") idx + 1 else null,
                                                onClick = { onOpenMedia(item) }
                                            )
                                        }
                                    }
                                    Spacer(modifier = Modifier.height(18.dp))
                                }
                            }

                            // 4. Dynamic MovieBox Sections ("See All" opens that exact section's content!)
                            items(feed.sections.distinctBy { it.id }, key = { it.id }) { section ->
                                val secList = section.items.distinctBy { it.id }
                                SectionHeaderRow(
                                    title = section.title,
                                    actionLabel = "See All",
                                    onActionClick = {
                                        val tl = section.title.lowercase()
                                        when {
                                            "bangla" in tl || "bengali" in tl -> onSelectTab("Bangla Dubbed")
                                            "hindi" in tl || "bollywood" in tl -> onSelectTab("Hindi Dubbed")
                                            "anime" in tl -> onSelectTab("Anime")
                                            else -> openedSection = section.title to secList
                                        }
                                    }
                                )
                                Spacer(modifier = Modifier.height(10.dp))
                                LazyRow(
                                    contentPadding = PaddingValues(horizontal = 12.dp),
                                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                                ) {
                                    itemsIndexed(
                                        secList,
                                        key = { idx, item -> "${section.id}_${item.id}_$idx" }
                                    ) { idx, item ->
                                        PosterCard(
                                            item = item,
                                            rankNumber = if (section.isRanked && idx < 10) idx + 1 else null,
                                            onClick = { onOpenMedia(item) }
                                        )
                                    }
                                }
                                Spacer(modifier = Modifier.height(18.dp))
                            }

                            // 5. Trending Now (shown if not already in sections)
                            val hasTrendingSection = feed.sections.any { it.title.contains("trending", ignoreCase = true) }
                            val fallbackTrending = feed.trendingItems.ifEmpty { homeState.ranking }.distinctBy { it.id }
                            if (!hasTrendingSection && fallbackTrending.isNotEmpty()) {
                                item(key = "ranking_top10") {
                                    SectionHeaderRow(
                                        title = "Trending Now",
                                        actionLabel = "See All",
                                        onActionClick = { openedSection = "Trending Now" to fallbackTrending }
                                    )
                                    Spacer(modifier = Modifier.height(10.dp))
                                    LazyRow(
                                        contentPadding = PaddingValues(horizontal = 12.dp),
                                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                                    ) {
                                        itemsIndexed(
                                            fallbackTrending.take(20),
                                            key = { idx, it -> "tr_${it.id}_$idx" }
                                        ) { index, item ->
                                            PosterCard(
                                                item = item,
                                                onClick = { onOpenMedia(item) },
                                                rankNumber = if (index < 10) index + 1 else null
                                            )
                                        }
                                    }
                                    Spacer(modifier = Modifier.height(18.dp))
                                }
                            }

                            // 6. Extra Quick Category Shelves if not already present (Hollywood, Anime, Bangla Dubbed, Hindi Dubbed)
                            val extraShelves = listOf<Triple<String, List<MediaItem>, String?>>(
                                Triple("Hollywood Hits", allPool.filter {
                                    "united states" in it.country.lowercase() || "usa" in it.country.lowercase() || "hollywood" in it.title.lowercase() || "english" in it.languageBadge.lowercase()
                                }, null),
                                Triple("Hindi & Bollywood", allPool.filter {
                                    "hindi" in it.title.lowercase() || "hindi" in it.languageBadge.lowercase() || "india" in it.country.lowercase()
                                }, "Hindi Dubbed"),
                                Triple("Bangla Dubbed & Natok", allPool.filter {
                                    "bangla" in it.title.lowercase() || "bengali" in it.title.lowercase() || "bangla" in it.languageBadge.lowercase() || "bangladesh" in it.country.lowercase()
                                }, "Bangla Dubbed"),
                                Triple("Anime Universe", allPool.filter {
                                    it.mediaType == MediaCategoryType.ANIME || it.genres.any { g -> g.contains("anim", true) } || it.country.contains("japan", true)
                                }, "Anime")
                            ).filter { (title, items, _) ->
                                items.size >= 4 && feed.sections.none { s -> s.title.equals(title, ignoreCase = true) }
                            }

                            items(extraShelves, key = { "extra_${it.first}" }) { (title, shelfItems, targetTab) ->
                                SectionHeaderRow(
                                    title = title,
                                    actionLabel = "See All",
                                    onActionClick = {
                                        if (targetTab != null) onSelectTab(targetTab)
                                        else openedSection = title to shelfItems
                                    }
                                )
                                Spacer(modifier = Modifier.height(10.dp))
                                LazyRow(
                                    contentPadding = PaddingValues(horizontal = 12.dp),
                                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                                ) {
                                    itemsIndexed(
                                        shelfItems.take(18),
                                        key = { idx, item -> "ex_${title}_${item.id}_$idx" }
                                    ) { _, item ->
                                        PosterCard(item = item, onClick = { onOpenMedia(item) })
                                    }
                                }
                                Spacer(modifier = Modifier.height(18.dp))
                            }
                            }
                        }
                    }
                }
            }
        }

        }

        // STICKY TOP HEADER (logo + wordmark + round search button, then red pill category tabs)
        Column(
            modifier = Modifier
                .align(Alignment.TopCenter)
                .fillMaxWidth()
                .liquidGlass(
                    RoundedCornerShape(bottomStart = 26.dp, bottomEnd = 26.dp),
                    state = homeHaze
                )
                .statusBarsPadding()
                .padding(top = 6.dp, bottom = 8.dp)
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                // Cyntria Hexagon Logo + Aurora Wordmark
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(12.dp))
                        .clickable {
                            if (openedSection != null) {
                                openedSection = null
                            } else if (homeState.selectedTab != "All") {
                                onSelectTab("All")
                            } else {
                                pullRefreshing = true
                                onRetry()
                            }
                        }
                        .testTag("source_switcher_chip"),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Image(
                        painter = painterResource(id = R.drawable.cinedor_logo),
                        contentDescription = "Cyntria",
                        modifier = Modifier.size(32.dp)
                    )
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = buildAnnotatedString {
                            withStyle(SpanStyle(fontWeight = FontWeight.Medium, color = TextPrimary)) { append("Cyn") }
                            withStyle(
                                SpanStyle(
                                    fontWeight = FontWeight.Black,
                                    brush = Brush.horizontalGradient(listOf(Color(0xFF00F2FE), CinetorRed, Color(0xFFA855F7)))
                                )
                            ) { append("tria") }
                        },
                        style = MaterialTheme.typography.titleLarge.copy(
                            fontSize = 20.sp,
                            letterSpacing = 0.5.sp
                        ),
                        maxLines = 1
                    )
                    if (pullRefreshing) {
                        Spacer(modifier = Modifier.width(8.dp))
                        CircularProgressIndicator(
                            color = CinetorRed,
                            strokeWidth = 2.dp,
                            modifier = Modifier.size(16.dp)
                        )
                    }
                }

                Spacer(modifier = Modifier.weight(1f))

                // Compact matching Cyntria Corner Pills: Search + Watchlist
                Row(
                    modifier = Modifier
                        .height(34.dp)
                        .clip(CircleShape)
                        .background(ObsidianCard)
                        .border(1.dp, CinetorRed.copy(alpha = 0.45f), CircleShape)
                        .clickable(onClick = onOpenSearch)
                        .padding(horizontal = 12.dp)
                        .testTag("home_search_button"),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Search,
                        contentDescription = "Search ${tickerTitles[tickerIndex % tickerTitles.size]}",
                        tint = Color(0xFF00F2FE),
                        modifier = Modifier.size(15.dp)
                    )
                    Spacer(modifier = Modifier.width(5.dp))
                    Text(
                        text = "Search",
                        style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold, fontSize = 12.sp),
                        color = TextPrimary,
                        maxLines = 1
                    )
                }

                Spacer(modifier = Modifier.width(8.dp))

                Row(
                    modifier = Modifier
                        .height(34.dp)
                        .clip(CircleShape)
                        .background(ObsidianCard)
                        .border(1.dp, Color(0xFFA855F7).copy(alpha = 0.45f), CircleShape)
                        .clickable(onClick = onOpenWatchlist)
                        .padding(horizontal = 12.dp)
                        .testTag("home_watchlist_button"),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Bookmark,
                        contentDescription = "Watchlist",
                        tint = Color(0xFFC084FC),
                        modifier = Modifier.size(15.dp)
                    )
                    Spacer(modifier = Modifier.width(5.dp))
                    Text(
                        text = "Watchlist",
                        style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold, fontSize = 12.sp),
                        color = TextPrimary,
                        maxLines = 1
                    )
                }
            }
        }
    }
}

@Composable
private fun MovieBoxSubFilterRow(
    tabs: List<String>,
    selected: String,
    onSelect: (String) -> Unit
) {
    LazyRow(
        contentPadding = PaddingValues(horizontal = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        items(tabs) { tab ->
            val isSelected = selected == tab
            Box(
                modifier = Modifier
                    .height(32.dp)
                    .clip(CircleShape)
                    .background(if (isSelected) CinetorRed else ChipBg)
                    .border(1.dp, if (isSelected) CinetorRed else ChipBorder, CircleShape)
                    .clickable { onSelect(tab) }
                    .padding(horizontal = 14.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = tab,
                    style = MaterialTheme.typography.labelLarge.copy(
                        fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                        fontSize = 13.sp
                    ),
                    color = if (isSelected) OnAccent else TextPrimary.copy(alpha = 0.85f)
                )
            }
        }
    }
}

@Composable
private fun ContinueWatchingSection(
    history: List<WatchHistoryItem>,
    onResumeHistory: (WatchHistoryItem) -> Unit,
    onRemoveHistory: (String) -> Unit = {}
) {
    Column {
        SectionHeaderRow(title = "Continue Watching")
        Spacer(modifier = Modifier.height(10.dp))
        LazyRow(
            contentPadding = PaddingValues(horizontal = 12.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            items(history.distinctBy { it.id }.take(10), key = { it.id }) { entry ->
                ContinueWatchingCard(
                    history = entry,
                    onClick = { onResumeHistory(entry) },
                    onRemove = { onRemoveHistory(entry.id) }
                )
            }
        }
    }
}
