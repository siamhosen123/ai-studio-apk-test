package com.example.ui.screens

import com.example.ui.components.glassAccent
import com.example.ui.components.glassBubble
import com.example.ui.components.glassBackground
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.material.icons.rounded.RecordVoiceOver
import com.example.ui.components.QualityLadder
import com.example.ui.theme.CinetorRedSoft
import com.example.ui.theme.ChipBg
import com.example.ui.components.splitTitleTag
import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.content.pm.ActivityInfo
import androidx.activity.compose.BackHandler
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.compose.ui.draw.shadow
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.rounded.PlaylistAdd
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ClosedCaption
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.HighQuality
import androidx.compose.material.icons.rounded.LiveTv
import androidx.compose.material.icons.rounded.Movie
import androidx.compose.material.icons.rounded.OpenInFull
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.example.R
import com.example.data.model.CaptionTrack
import com.example.data.model.CastMember
import com.example.data.model.CommentItem
import com.example.data.model.MediaCategoryType
import com.example.data.model.MediaDetail
import com.example.data.model.MediaItem
import com.example.data.model.StaffDetail
import com.example.data.model.StreamOption
import com.example.ui.components.ApiErrorOrKeyCard
import com.example.ui.components.CinePulseVideoPlayer
import com.example.ui.components.PosterCard
import com.example.ui.components.SectionHeaderRow
import androidx.compose.material.icons.rounded.Download
import com.example.ui.components.DownloadQualitySheet
import com.example.ui.components.PipState
import com.example.ui.theme.CinetorRedDark
import com.example.ui.theme.AccentBright
import com.example.ui.theme.OnAccent
import com.example.ui.theme.OnMediaText
import com.example.ui.theme.CinemaGold
import com.example.ui.theme.CinedorGradientColors
import com.example.ui.theme.CinedorMagenta
import com.example.ui.theme.CinedorPink
import com.example.ui.theme.CinedorTintedSurface
import com.example.ui.theme.CrimsonPrimary
import com.example.ui.theme.ObsidianBackground
import com.example.ui.theme.ObsidianBorder
import com.example.ui.theme.ObsidianCard
import com.example.ui.theme.ObsidianSurface
import com.example.ui.theme.ObsidianSurfaceVariant
import com.example.ui.theme.TextMuted
import com.example.ui.theme.TextPrimary
import com.example.ui.theme.TextSecondary
import com.example.ui.viewmodel.DetailUiState
import com.example.ui.viewmodel.UiState

private tailrec fun Context.findActivity(): Activity? = when (this) {
    is Activity -> this
    is ContextWrapper -> baseContext.findActivity()
    else -> null
}

/**
 * 100% MovieBox-faithful Detail & Video Player Screen (matching screenshots 132502 & 132504),
 * using Cinedor's Violet -> Magenta -> Pink logo accents.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DetailPlayerScreen(
    state: DetailUiState,
    isInWatchlist: Boolean,
    staffState: UiState<StaffDetail>? = null,
    onBack: () -> Unit,
    onToggleWatchlist: (MediaItem) -> Unit,
    onSelectEpisode: (season: Int, episode: Int) -> Unit,
    onSelectStream: (StreamOption) -> Unit,
    onSelectCaption: (CaptionTrack?) -> Unit,
    onRetryStream: () -> Unit,
    onRetryDetail: () -> Unit,
    onOpenRelated: (MediaItem) -> Unit,
    onOpenStaff: (CastMember) -> Unit = {},
    onCloseStaff: () -> Unit = {},
    onProgressUpdate: (positionMs: Long, durationMs: Long) -> Unit,
    onStreamExhausted: (StreamOption, Int?) -> Boolean,
    miniMode: Boolean = false,
    onExpandMini: () -> Unit = {},
    onCloseMini: () -> Unit = {},
    onOpenDownloads: () -> Unit = {}
) {
    val context = LocalContext.current
    var isFullscreen by remember { mutableStateOf(false) }
    var infoExpanded by remember { mutableStateOf(false) }
    var subtitlesExpanded by remember { mutableStateOf(false) }
    var allEpisodesExpanded by remember { mutableStateOf(false) }
    var qualityDropdownExpanded by remember { mutableStateOf(false) }
    var seasonDropdownExpanded by remember { mutableStateOf(false) }
    var selectedBottomTab by remember { mutableIntStateOf(0) }
    var downloadSheetOpen by remember { mutableStateOf(false) }

    DisposableEffect(isFullscreen) {
        val activity = context.findActivity()
        activity?.requestedOrientation = if (isFullscreen) {
            ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
        } else {
            ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
        }
        val window = activity?.window
        if (window != null) {
            val controller = WindowCompat.getInsetsController(window, window.decorView)
            controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            if (isFullscreen) {
                controller.hide(WindowInsetsCompat.Type.systemBars())
            } else {
                controller.show(WindowInsetsCompat.Type.systemBars())
            }
        }
        onDispose {
            activity?.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
            activity?.window?.let { w ->
                WindowCompat.getInsetsController(w, w.decorView).show(WindowInsetsCompat.Type.systemBars())
            }
        }
    }

    LaunchedEffect(miniMode) { if (miniMode) isFullscreen = false }

    BackHandler(enabled = !miniMode) {
        if (isFullscreen) {
            isFullscreen = false
        } else {
            onBack()
        }
    }

    val item = state.selectedItem ?: return

    if (downloadSheetOpen) {
        val dlDetail: MediaDetail? = (state.detailState as? UiState.Success)?.data
        val dlTitle = buildString {
            append((dlDetail?.item ?: item).title)
            if (dlDetail?.seasons?.isNotEmpty() == true) {
                append(" S${state.selectedSeason}E${state.selectedEpisode}")
            }
        }
        DownloadQualitySheet(
            title = dlTitle,
            streams = state.streams,
            onDismiss = { downloadSheetOpen = false },
            posterUrl = (dlDetail?.item ?: item).posterUrl.ifBlank { item.posterUrl },
            onOpenDownloads = {
                downloadSheetOpen = false
                isFullscreen = false
                onOpenDownloads()
            }
        )
    }

    val detail: MediaDetail? = (state.detailState as? UiState.Success)?.data
    val displayItem = detail?.item ?: item
    val seasons = detail?.seasons.orEmpty()
    val currentSeason = seasons.firstOrNull { it.seasonNumber == state.selectedSeason } ?: seasons.firstOrNull()
    val nextEpisodePair = remember(seasons, state.selectedSeason, state.selectedEpisode) {
        val curList = currentSeason?.episodes.orEmpty()
        val curIdx = curList.indexOfFirst { it.season == state.selectedSeason && it.episode == state.selectedEpisode }
        when {
            curIdx >= 0 && curIdx + 1 < curList.size -> curList[curIdx + 1].season to curList[curIdx + 1].episode
            else -> {
                val sIdx = seasons.indexOfFirst { it.seasonNumber == state.selectedSeason }
                if (sIdx >= 0 && sIdx + 1 < seasons.size) {
                    val ns = seasons[sIdx + 1]
                    ns.episodes.firstOrNull()?.let { ns.seasonNumber to it.episode }
                } else null
            }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .then(if (isFullscreen || PipState.inPip || miniMode) Modifier.background(Color.Black) else Modifier.glassBackground())
            .then(
                if (isFullscreen || PipState.inPip || miniMode) Modifier else Modifier.statusBarsPadding().navigationBarsPadding()
            )
    ) {
        // Cyntria Top Sticky Cinema Header
        if (!isFullscreen && !PipState.inPip && !miniMode) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(Color(0xFF07090E).copy(alpha = 0.94f))
                    .padding(horizontal = 12.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Row(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(Color.White.copy(alpha = 0.08f))
                        .border(1.dp, Color.White.copy(alpha = 0.14f), CircleShape)
                        .clickable { onBack() }
                        .padding(horizontal = 12.dp, vertical = 7.dp)
                        .testTag("detail_back_button"),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        imageVector = Icons.AutoMirrored.Rounded.ArrowBack,
                        contentDescription = "Back",
                        tint = CinedorMagenta,
                        modifier = Modifier.size(16.dp)
                    )
                    Spacer(modifier = Modifier.width(5.dp))
                    Text("Back", color = TextPrimary, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                }
                Spacer(modifier = Modifier.width(10.dp))
                Text(
                    text = displayItem.title,
                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Black, fontSize = 14.sp),
                    color = TextPrimary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f)
                )
                if (seasons.isNotEmpty() || state.selectedSeason > 1 || state.selectedEpisode > 1) {
                    Spacer(modifier = Modifier.width(6.dp))
                    Box(
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(CinetorRedSoft)
                            .border(0.8.dp, CinedorMagenta.copy(alpha = 0.45f), CircleShape)
                            .padding(horizontal = 8.dp, vertical = 3.dp)
                    ) {
                        Text(
                            text = "S${state.selectedSeason} • E${state.selectedEpisode}",
                            style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold, fontSize = 10.5.sp),
                            color = CinedorMagenta,
                            maxLines = 1
                        )
                    }
                }
                if (nextEpisodePair != null) {
                    Spacer(modifier = Modifier.width(6.dp))
                    Row(
                        modifier = Modifier
                            .clip(CircleShape)
                            .glassBubble(CircleShape)
                            .clickable { onSelectEpisode(nextEpisodePair.first, nextEpisodePair.second) }
                            .padding(horizontal = 10.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("Next", color = TextPrimary, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                        Spacer(modifier = Modifier.width(3.dp))
                        Icon(Icons.Rounded.SkipNext, contentDescription = "Next Episode", tint = CinedorMagenta, modifier = Modifier.size(15.dp))
                    }
                }
                Spacer(modifier = Modifier.width(6.dp))
                Row(
                    modifier = Modifier
                        .clip(CircleShape)
                        .glassBubble(CircleShape)
                        .clickable { PipState.inAppMini = true }
                        .padding(horizontal = 10.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(Icons.Rounded.OpenInFull, contentDescription = "Mini Player", tint = CinedorMagenta, modifier = Modifier.size(14.dp))
                }
            }
            HorizontalDivider(color = ObsidianBorder.copy(alpha = 0.6f))
        }

        // Single unified Media3 Video Player Area — stays mounted across fullscreen toggles without reloading!
        Box(
            modifier = if (isFullscreen || PipState.inPip || miniMode) {
                Modifier
                    .fillMaxSize()
                    .background(Color.Black)
            } else {
                Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 12.dp, vertical = 10.dp)
                    .aspectRatio(16f / 9f)
                    .shadow(16.dp, RoundedCornerShape(20.dp), spotColor = CinedorMagenta.copy(alpha = 0.25f))
                    .clip(RoundedCornerShape(20.dp))
                    .background(Color.Black)
                    .border(1.dp, CinedorMagenta.copy(alpha = 0.45f), RoundedCornerShape(20.dp))
            }
        ) {
            val activeStream = state.selectedStream
            val detailForTitle: MediaDetail? = (state.detailState as? UiState.Success)?.data
            val playerTitle = buildString {
                append((detailForTitle?.item ?: item).title)
                if ((detailForTitle?.seasons?.isNotEmpty() == true) || state.selectedSeason > 1 || state.selectedEpisode > 1) {
                    append(" • S${state.selectedSeason} E${state.selectedEpisode}")
                }
            }
            when {
                activeStream != null -> {
                    CinePulseVideoPlayer(
                        title = playerTitle,
                        stream = activeStream,
                        streams = state.streams,
                        caption = state.selectedCaption,
                        captions = state.captions,
                        initialPositionMs = state.resumePositionMs,
                        isFullscreen = isFullscreen,
                        onBack = {
                            if (isFullscreen) isFullscreen = false else onBack()
                        },
                        onToggleFullscreen = { isFullscreen = !isFullscreen },
                        onSelectStream = onSelectStream,
                        onSelectCaption = onSelectCaption,
                        onProgressUpdate = onProgressUpdate,
                        onStreamExhausted = onStreamExhausted,
                        onRefreshStream = onRetryStream,
                        modifier = Modifier.fillMaxSize()
                    )
                }

                else -> {
                    AsyncImage(
                        model = item.backdropUrl.ifBlank { item.posterUrl },
                        contentDescription = item.title,
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize()
                    )
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .background(Color.Black.copy(alpha = 0.55f)),
                        contentAlignment = Alignment.Center
                    ) {
                        if (state.isStreamLoading) {
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                CircularProgressIndicator(color = CinedorMagenta, strokeWidth = 3.dp)
                                Spacer(modifier = Modifier.height(10.dp))
                                Text(
                                    text = "Cyntria Loading...",
                                    style = MaterialTheme.typography.labelLarge,
                                    color = OnMediaText
                                )
                            }
                        } else {
                            Column(
                                horizontalAlignment = Alignment.CenterHorizontally,
                                modifier = Modifier.padding(horizontal = 24.dp)
                            ) {
                                Text(
                                    text = state.streamError ?: "Tap retry to load stream",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = OnMediaText
                                )
                                Spacer(modifier = Modifier.height(10.dp))
                                Box(
                                    modifier = Modifier
                                        .clip(CircleShape)
                                        .background(Brush.horizontalGradient(CinedorGradientColors))
                                        .clickable(onClick = onRetryStream)
                                        .padding(horizontal = 18.dp, vertical = 10.dp)
                                ) {
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        Icon(Icons.Rounded.PlayArrow, contentDescription = null, tint = OnAccent)
                                        Spacer(modifier = Modifier.width(4.dp))
                                        Text("Load Stream", style = MaterialTheme.typography.labelLarge, color = OnAccent)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        if (isFullscreen || PipState.inPip || miniMode) return@Column

        // Cyntria Website Scrollable Body Below Player
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = 32.dp)
        ) {
            // 1. Glass Player Controls Toolbar (Quality | Captions | In-App Download)
            item(key = "player_controls_toolbar") {
                Surface(
                    shape = RoundedCornerShape(18.dp),
                    color = ObsidianCard,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 12.dp)
                        .border(1.dp, ObsidianBorder, RoundedCornerShape(18.dp))
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 10.dp, vertical = 9.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        // Quality Dropdown Selector
                        Box {
                            val activeQual = state.selectedStream?.let { it.quality.ifBlank { it.label } } ?: "Auto"
                            Row(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(ObsidianSurface)
                                    .border(1.dp, ObsidianBorder, RoundedCornerShape(10.dp))
                                    .clickable(enabled = state.streams.isNotEmpty()) { qualityDropdownExpanded = true }
                                    .padding(horizontal = 10.dp, vertical = 7.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(Icons.Rounded.HighQuality, contentDescription = "Quality", tint = CinedorMagenta, modifier = Modifier.size(16.dp))
                                Spacer(modifier = Modifier.width(5.dp))
                                Text(activeQual.take(10), color = TextPrimary, fontSize = 12.sp, fontWeight = FontWeight.Bold, maxLines = 1)
                                Icon(Icons.Rounded.ExpandMore, contentDescription = null, tint = TextSecondary, modifier = Modifier.size(15.dp))
                            }
                            DropdownMenu(
                                expanded = qualityDropdownExpanded,
                                onDismissRequest = { qualityDropdownExpanded = false }
                            ) {
                                state.streams.forEach { opt ->
                                    val lbl = buildString {
                                        append(opt.quality.ifBlank { opt.label }.ifBlank { "HD" })
                                        if (opt.audioLanguage.isNotBlank()) append(" • ${opt.audioLanguage}")
                                        if (opt.sizeText.isNotBlank()) append(" (${opt.sizeText})")
                                    }
                                    DropdownMenuItem(
                                        text = {
                                            Text(
                                                lbl,
                                                fontWeight = if (opt.url == state.selectedStream?.url) FontWeight.Bold else FontWeight.Normal,
                                                color = if (opt.url == state.selectedStream?.url) CinedorMagenta else TextPrimary
                                            )
                                        },
                                        onClick = {
                                            qualityDropdownExpanded = false
                                            onSelectStream(opt)
                                        }
                                    )
                                }
                            }
                        }

                        // Captions Dropdown Selector
                        if (state.captions.isNotEmpty()) {
                            Row(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(ObsidianSurface)
                                    .border(
                                        1.dp,
                                        if (state.selectedCaption != null) CinedorMagenta.copy(alpha = 0.5f) else ObsidianBorder,
                                        RoundedCornerShape(10.dp)
                                    )
                                    .clickable { subtitlesExpanded = !subtitlesExpanded }
                                    .padding(horizontal = 10.dp, vertical = 7.dp)
                                    .testTag("detail_subtitles_toggle"),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(Icons.Rounded.ClosedCaption, contentDescription = "Captions", tint = CinedorMagenta, modifier = Modifier.size(16.dp))
                                Spacer(modifier = Modifier.width(5.dp))
                                Text(
                                    text = state.selectedCaption?.label?.take(10) ?: "CC Off",
                                    color = TextPrimary,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Bold,
                                    maxLines = 1
                                )
                            }
                        }

                        Spacer(modifier = Modifier.weight(1f))

                        // Cyan-Blue Gradient In-App Download Button
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(Brush.horizontalGradient(CinedorGradientColors))
                                .clickable { downloadSheetOpen = true }
                                .padding(horizontal = 14.dp, vertical = 8.dp)
                                .testTag("detail_download_button"),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Rounded.Download, contentDescription = "Download", tint = Color(0xFF080B12), modifier = Modifier.size(16.dp))
                            Spacer(modifier = Modifier.width(5.dp))
                            Text("Download", color = Color(0xFF080B12), fontSize = 12.sp, fontWeight = FontWeight.Black, maxLines = 1)
                        }
                    }
                }

                // Expandable Subtitle Pills Row
                AnimatedVisibility(visible = subtitlesExpanded && state.captions.isNotEmpty()) {
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 12.dp),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        modifier = Modifier.padding(top = 8.dp)
                    ) {
                        item {
                            FilterChip(
                                selected = state.selectedCaption == null,
                                onClick = { onSelectCaption(null) },
                                label = { Text("Off", style = MaterialTheme.typography.labelMedium) }
                            )
                        }
                        items(state.captions.distinctBy { it.url }, key = { it.url }) { track ->
                            FilterChip(
                                selected = state.selectedCaption?.url == track.url,
                                onClick = { onSelectCaption(track) },
                                label = { Text(track.label, style = MaterialTheme.typography.labelMedium) },
                                colors = FilterChipDefaults.filterChipColors(
                                    selectedContainerColor = CinedorTintedSurface,
                                    selectedLabelColor = CinedorMagenta,
                                    containerColor = ObsidianCard,
                                    labelColor = TextSecondary
                                )
                            )
                        }
                    }
                }
                Spacer(modifier = Modifier.height(12.dp))
            }

            // 2. Seasons & Episodes Glass Card (Cyntria Website 5-Column Grid!)
            if (currentSeason != null && currentSeason.episodes.isNotEmpty()) {
                item(key = "seasons_episodes_card") {
                    Surface(
                        shape = RoundedCornerShape(20.dp),
                        color = ObsidianCard,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 12.dp)
                            .border(1.dp, ObsidianBorder, RoundedCornerShape(20.dp))
                    ) {
                        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(
                                    text = "Seasons & Episodes",
                                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.ExtraBold, fontSize = 15.sp),
                                    color = TextPrimary
                                )
                                Box(
                                    modifier = Modifier
                                        .clip(CircleShape)
                                        .glassBubble(CircleShape)
                                        .padding(horizontal = 10.dp, vertical = 3.dp)
                                ) {
                                    Text(
                                        text = "${currentSeason.episodes.size} Eps",
                                        style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold),
                                        color = CinedorMagenta
                                    )
                                }
                            }

                            if (seasons.size > 1) {
                                LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    items(seasons, key = { it.seasonNumber }) { se ->
                                        val sel = se.seasonNumber == currentSeason.seasonNumber
                                        Box(
                                            modifier = Modifier
                                                .clip(CircleShape)
                                                .then(if (sel) Modifier.glassAccent(CircleShape) else Modifier.glassBubble(CircleShape))
                                                .clickable {
                                                    val firstEp = se.episodes.firstOrNull()?.episode ?: 1
                                                    onSelectEpisode(se.seasonNumber, firstEp)
                                                }
                                                .padding(horizontal = 14.dp, vertical = 6.dp)
                                        ) {
                                            Text(
                                                text = se.title,
                                                style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                                                color = if (sel) OnAccent else TextPrimary
                                            )
                                        }
                                    }
                                }
                            }

                            val epList = if (!allEpisodesExpanded && currentSeason.episodes.size > 25) {
                                currentSeason.episodes.take(25)
                            } else currentSeason.episodes

                            epList.chunked(5).forEach { rowEps ->
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                                ) {
                                    rowEps.forEach { ep ->
                                        val selected = state.selectedSeason == ep.season && state.selectedEpisode == ep.episode
                                        Box(
                                            modifier = Modifier
                                                .weight(1f)
                                                .height(42.dp)
                                                .clip(RoundedCornerShape(10.dp))
                                                .background(
                                                    if (selected) Brush.horizontalGradient(CinedorGradientColors)
                                                    else Brush.verticalGradient(listOf(ObsidianSurface, ObsidianSurface))
                                                )
                                                .border(
                                                    1.dp,
                                                    if (selected) Color.Transparent else ObsidianBorder,
                                                    RoundedCornerShape(10.dp)
                                                )
                                                .clickable { onSelectEpisode(ep.season, ep.episode) }
                                                .testTag("episode_chip_${ep.season}_${ep.episode}"),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Text(
                                                text = ep.episode.toString().padStart(2, '0'),
                                                style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.Bold),
                                                color = if (selected) Color(0xFF080B12) else TextPrimary
                                            )
                                        }
                                    }
                                    repeat(5 - rowEps.size) { Spacer(modifier = Modifier.weight(1f)) }
                                }
                            }

                            if (currentSeason.episodes.size > 25) {
                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(10.dp))
                                        .glassBubble(RoundedCornerShape(10.dp))
                                        .clickable { allEpisodesExpanded = !allEpisodesExpanded }
                                        .padding(vertical = 8.dp)
                                        .testTag("episodes_all_toggle"),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text(
                                        text = if (allEpisodesExpanded) "Show Less Episodes" else "Show All ${currentSeason.episodes.size} Episodes",
                                        style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                                        color = CinedorMagenta
                                    )
                                }
                            }
                        }
                    }
                    Spacer(modifier = Modifier.height(12.dp))
                }
            }

            // 3. Audio & Dubs Glass Card (matches Cyntria Website #detailDubsBox!)
            item(key = "audio_dubs_card") {
                val baseTitle = splitTitleTag(displayItem.title).first
                val currentTag = splitTitleTag(displayItem.title).second
                val isOrigAudio: (com.example.data.model.StreamOption) -> Boolean = { o ->
                    val a = o.audioLanguage.lowercase()
                    a.isBlank() || "orig" in a || "japanese" in a || "korean" in a
                }
                val origStreams = state.streams.filter(isOrigAudio)
                val dubStreams = state.streams.filterNot(isOrigAudio)
                val dubLangs = dubStreams.map { it.audioLanguage }.filter { it.isNotBlank() }.distinct()
                val apiDubs = detail?.dubVersions.orEmpty()
                val relatedVersions = detail?.related.orEmpty().filter { r ->
                    r.id != displayItem.id && splitTitleTag(r.title).first.equals(baseTitle, ignoreCase = true)
                }
                val relatedDubs = relatedVersions.filter { splitTitleTag(it.title).second.isNotBlank() }
                val relatedOriginal = relatedVersions.firstOrNull { splitTitleTag(it.title).second.isBlank() }
                val dubMode = (state.selectedStream?.let { !isOrigAudio(it) } == true) || (currentTag.isNotBlank() && dubStreams.isEmpty())

                data class AudioOpt(val key: String, val name: String, val selected: Boolean, val onPick: () -> Unit)
                val audioOpts = buildList {
                    // 1. Official MovieBox Dubs from /detail dubs[] array (100% matching Cyntria Website #detailDubsBox!)
                    apiDubs.forEach { d ->
                        val isCur = d.subjectId == displayItem.id
                        add(AudioOpt("dub_${d.subjectId}", d.label, isCur) {
                            if (!isCur) {
                                onOpenRelated(
                                    displayItem.copy(
                                        id = d.subjectId,
                                        detailPath = d.detailPath.ifBlank { displayItem.detailPath },
                                        languageBadge = d.label
                                    )
                                )
                            }
                        })
                    }
                    if (apiDubs.isEmpty() && (origStreams.isNotEmpty() || relatedOriginal != null)) {
                        add(AudioOpt("orig", "Original", !dubMode) {
                            if (currentTag.isNotBlank() && relatedOriginal != null && dubStreams.isEmpty()) onOpenRelated(relatedOriginal)
                            else {
                                val t = origStreams.firstOrNull { it.quality == state.selectedStream?.quality } ?: origStreams.firstOrNull()
                                if (t != null && t.url != state.selectedStream?.url) onSelectStream(t)
                            }
                        })
                    }
                    if (apiDubs.isEmpty() && currentTag.isNotBlank() && dubStreams.isEmpty()) {
                        add(AudioOpt("cur_$currentTag", currentTag, true) {})
                    }
                    dubLangs.forEach { lang ->
                        add(AudioOpt("dl_$lang", lang, state.selectedStream?.audioLanguage == lang) {
                            val t = dubStreams.filter { it.audioLanguage == lang }
                            val pick = t.firstOrNull { it.quality == state.selectedStream?.quality } ?: t.firstOrNull()
                            if (pick != null) onSelectStream(pick)
                        })
                    }
                    relatedDubs.forEach { r ->
                        add(AudioOpt("rd_${r.id}", splitTitleTag(r.title).second, false) { onOpenRelated(r) })
                    }
                }.distinctBy { it.name.lowercase() }

                val audioCfg = com.example.ui.components.RemoteConsole.config
                if ((audioCfg?.audioDubsOn ?: true) && audioOpts.isNotEmpty()) {
                    Surface(
                        shape = RoundedCornerShape(20.dp),
                        color = ObsidianCard,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 12.dp)
                            .border(1.dp, ObsidianBorder, RoundedCornerShape(20.dp))
                    ) {
                        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Icon(Icons.Rounded.RecordVoiceOver, contentDescription = null, tint = CinedorMagenta, modifier = Modifier.size(16.dp))
                                Spacer(modifier = Modifier.width(6.dp))
                                Text(
                                    text = audioCfg?.audioDubsTitle?.ifBlank { null } ?: "AUDIO & DUBS",
                                    style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.Black, fontSize = 12.sp),
                                    color = TextSecondary
                                )
                            }
                            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                items(audioOpts, key = { it.key }) { opt ->
                                    Box(
                                        modifier = Modifier
                                            .clip(CircleShape)
                                            .then(if (opt.selected) Modifier.glassAccent(CircleShape) else Modifier.glassBubble(CircleShape))
                                            .clickable(enabled = !opt.selected) { opt.onPick() }
                                            .padding(horizontal = 14.dp, vertical = 7.dp)
                                    ) {
                                        Text(
                                            text = opt.name,
                                            style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                                            color = if (opt.selected) OnAccent else TextPrimary
                                        )
                                    }
                                }
                            }
                        }
                    }
                    Spacer(modifier = Modifier.height(12.dp))
                }
            }

            // 4. Poster + Meta Badges + My List / Share Card (matches Cyntria Website Side Info Card!)
            item(key = "poster_meta_card") {
                Surface(
                    shape = RoundedCornerShape(20.dp),
                    color = ObsidianCard,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 12.dp)
                        .border(1.dp, ObsidianBorder, RoundedCornerShape(20.dp))
                ) {
                    Row(
                        modifier = Modifier.padding(14.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        AsyncImage(
                            model = displayItem.posterUrl.ifBlank { item.posterUrl }.ifBlank { displayItem.backdropUrl },
                            contentDescription = displayItem.title,
                            contentScale = ContentScale.Crop,
                            modifier = Modifier
                                .width(84.dp)
                                .aspectRatio(0.67f)
                                .clip(RoundedCornerShape(12.dp))
                                .background(ObsidianSurfaceVariant)
                                .border(1.dp, ObsidianBorder, RoundedCornerShape(12.dp))
                        )
                        Spacer(modifier = Modifier.width(14.dp))
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            DetailMetaChips(
                                rating = displayItem.rating,
                                chips = buildList {
                                    add(displayItem.mediaType.label.uppercase())
                                    if (displayItem.year.isNotBlank()) add(displayItem.year)
                                    if (detail?.durationText?.isNotBlank() == true) add(detail.durationText)
                                }
                            )
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(12.dp))
                                    .then(if (isInWatchlist) Modifier.glassAccent(RoundedCornerShape(12.dp)) else Modifier.glassBubble(RoundedCornerShape(12.dp)))
                                    .clickable { onToggleWatchlist(displayItem) }
                                    .padding(vertical = 9.dp)
                                    .testTag("detail_watchlist_button"),
                                horizontalArrangement = Arrangement.Center,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(
                                    imageVector = if (isInWatchlist) Icons.Rounded.Check else Icons.AutoMirrored.Rounded.PlaylistAdd,
                                    contentDescription = null,
                                    tint = if (isInWatchlist) OnAccent else CinedorMagenta,
                                    modifier = Modifier.size(16.dp)
                                )
                                Spacer(modifier = Modifier.width(6.dp))
                                Text(
                                    text = if (isInWatchlist) "Added to My List" else "Add to My List",
                                    style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                                    color = if (isInWatchlist) OnAccent else TextPrimary
                                )
                            }
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(12.dp))
                                    .glassBubble(RoundedCornerShape(12.dp))
                                    .clickable {
                                        val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                            type = "text/plain"
                                            putExtra(Intent.EXTRA_TEXT, "Watch ${displayItem.title} on Cyntria!")
                                        }
                                        context.startActivity(Intent.createChooser(sendIntent, "Share via"))
                                    }
                                    .padding(vertical = 9.dp)
                                    .testTag("detail_share_button"),
                                horizontalArrangement = Arrangement.Center,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(Icons.Rounded.Share, contentDescription = null, tint = CinedorMagenta, modifier = Modifier.size(16.dp))
                                Spacer(modifier = Modifier.width(6.dp))
                                Text("Share Link", style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold), color = TextPrimary)
                            }
                        }
                    }
                }
                Spacer(modifier = Modifier.height(12.dp))
            }

            // 5. Synopsis Card (matches Cyntria Website #detailTitle & #detailSynopsis!)
            item(key = "synopsis_card") {
                val headerSynopsis = detail?.synopsis?.ifBlank { displayItem.description }.orEmpty().ifBlank { displayItem.description }
                Surface(
                    shape = RoundedCornerShape(22.dp),
                    color = ObsidianCard,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 12.dp)
                        .border(1.dp, ObsidianBorder, RoundedCornerShape(22.dp))
                ) {
                    Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text(
                            text = displayItem.title,
                            style = MaterialTheme.typography.headlineSmall.copy(fontWeight = FontWeight.Black, fontSize = 21.sp),
                            color = TextPrimary
                        )
                        if (displayItem.genres.isNotEmpty()) {
                            Text(
                                text = displayItem.genres.filter { it.isNotBlank() }.take(5).joinToString("  •  "),
                                style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
                                color = CinedorMagenta
                            )
                        }
                        if (headerSynopsis.isNotBlank()) {
                            Text(
                                text = headerSynopsis,
                                style = MaterialTheme.typography.bodyMedium.copy(fontSize = 13.5.sp, lineHeight = 20.sp),
                                color = TextSecondary,
                                maxLines = if (infoExpanded) Int.MAX_VALUE else 4,
                                overflow = TextOverflow.Ellipsis
                            )
                            Text(
                                text = if (infoExpanded) "Show less" else "Read more",
                                style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                                color = CinedorMagenta,
                                modifier = Modifier
                                    .clickable { infoExpanded = !infoExpanded }
                                    .padding(vertical = 2.dp)
                            )
                        }
                    }
                }
                Spacer(modifier = Modifier.height(14.dp))
            }

            // 6. Cast & Crew
            val castList = detail?.cast.orEmpty()
            if (castList.isNotEmpty()) {
                item(key = "cast_crew_row") {
                    SectionHeaderRow(title = "Cast & Crew")
                    Spacer(modifier = Modifier.height(10.dp))
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 12.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        items(castList.distinctBy { it.id.ifBlank { it.name } }, key = { it.id.ifBlank { it.name } }) { member ->
                            Column(
                                modifier = Modifier
                                    .width(74.dp)
                                    .clip(RoundedCornerShape(10.dp))
                                    .clickable { onOpenStaff(member) }
                                    .padding(vertical = 4.dp),
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(58.dp)
                                        .clip(CircleShape)
                                        .border(1.5.dp, CinedorMagenta.copy(alpha = 0.55f), CircleShape)
                                        .background(ObsidianSurfaceVariant),
                                    contentAlignment = Alignment.Center
                                ) {
                                    if (member.avatarUrl.isNotBlank()) {
                                        AsyncImage(
                                            model = member.avatarUrl,
                                            contentDescription = member.name,
                                            contentScale = ContentScale.Crop,
                                            modifier = Modifier.fillMaxSize()
                                        )
                                    } else {
                                        Text(member.name.take(2).uppercase(), style = MaterialTheme.typography.labelSmall, color = TextSecondary)
                                    }
                                }
                                Spacer(modifier = Modifier.height(4.dp))
                                Text(
                                    text = member.name,
                                    style = MaterialTheme.typography.labelSmall.copy(fontSize = 11.sp, fontWeight = FontWeight.SemiBold),
                                    color = TextPrimary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    textAlign = androidx.compose.ui.text.style.TextAlign.Center
                                )
                            }
                        }
                    }
                    Spacer(modifier = Modifier.height(16.dp))
                }
            }

            // 7. More Like This (Zero Comments Section!)
            when (val detailState = state.detailState) {
                is UiState.Loading -> {
                    item(key = "detail_loading") {
                        Box(Modifier.fillMaxWidth().padding(20.dp), contentAlignment = Alignment.Center) {
                            CircularProgressIndicator(color = CinedorMagenta, strokeWidth = 2.5.dp)
                        }
                    }
                }
                is UiState.Error -> {
                    item(key = "detail_error") {
                        ApiErrorOrKeyCard(
                            message = detailState.message,
                            isApiKeyMissing = detailState.isApiKeyMissing,
                            onRetry = onRetryDetail
                        )
                    }
                }
                is UiState.Success -> {
                    if (detailState.data.related.isNotEmpty()) {
                        item(key = "more_like_this") {
                            SectionHeaderRow(title = "More Like This")
                            Spacer(modifier = Modifier.height(10.dp))
                            LazyRow(
                                contentPadding = PaddingValues(horizontal = 12.dp),
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                items(detailState.data.related.distinctBy { it.id }, key = { "rel_${it.id}" }) { rel ->
                                    PosterCard(item = rel, onClick = { onOpenRelated(rel) })
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (staffState != null) {
        ModalBottomSheet(
            onDismissRequest = onCloseStaff,
            containerColor = ObsidianSurface,
            contentColor = TextPrimary
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 16.dp, vertical = 8.dp)
            ) {
                when (staffState) {
                    is UiState.Loading -> {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 32.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            CircularProgressIndicator(color = CinedorMagenta)
                        }
                    }

                    is UiState.Error -> {
                        Text(
                            text = staffState.message,
                            style = MaterialTheme.typography.bodyMedium,
                            color = TextSecondary,
                            modifier = Modifier.padding(vertical = 20.dp)
                        )
                    }

                    is UiState.Success -> {
                        val staff = staffState.data
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Box(
                                modifier = Modifier
                                    .size(56.dp)
                                    .clip(CircleShape)
                                    .background(ObsidianCard),
                                contentAlignment = Alignment.Center
                            ) {
                                if (staff.member.avatarUrl.isNotBlank()) {
                                    AsyncImage(
                                        model = staff.member.avatarUrl,
                                        contentDescription = staff.member.name,
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize()
                                    )
                                } else {
                                    Text(
                                        text = staff.member.name.take(2).uppercase(),
                                        style = MaterialTheme.typography.titleMedium,
                                        color = TextSecondary
                                    )
                                }
                            }
                            Spacer(modifier = Modifier.width(12.dp))
                            Column {
                                Text(
                                    text = staff.member.name,
                                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                    color = TextPrimary
                                )
                                if (staff.member.role.isNotBlank()) {
                                    Text(
                                        text = staff.member.role,
                                        style = MaterialTheme.typography.labelMedium,
                                        color = CinedorMagenta
                                    )
                                }
                            }
                        }

                        if (staff.bio.isNotBlank()) {
                            Spacer(modifier = Modifier.height(10.dp))
                            Text(
                                text = staff.bio,
                                style = MaterialTheme.typography.bodySmall,
                                color = TextSecondary,
                                maxLines = 4,
                                overflow = TextOverflow.Ellipsis
                            )
                        }

                        Spacer(modifier = Modifier.height(14.dp))
                        Text(
                            text = "Known For",
                            style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold),
                            color = TextPrimary
                        )
                        Spacer(modifier = Modifier.height(10.dp))
                        if (staff.works.isEmpty()) {
                            Text(
                                text = "No filmography titles found yet.",
                                style = MaterialTheme.typography.bodySmall,
                                color = TextMuted,
                                modifier = Modifier.padding(bottom = 16.dp)
                            )
                        } else {
                            LazyRow(
                                horizontalArrangement = Arrangement.spacedBy(10.dp),
                                contentPadding = PaddingValues(bottom = 16.dp)
                            ) {
                                items(staff.works.take(12), key = { "${it.source}:${it.id}:${it.title}" }) { work ->
                                    PosterCard(
                                        item = work,
                                        onClick = {
                                            onCloseStaff()
                                            onOpenRelated(work)
                                        },
                                        modifier = Modifier.width(114.dp)
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
private fun DetailMetaChips(rating: String, chips: List<String>) {
    androidx.compose.foundation.layout.FlowRow(
        horizontalArrangement = Arrangement.spacedBy(6.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        if (rating.isNotBlank()) {
            Row(
                modifier = Modifier
                    .glassBubble(RoundedCornerShape(8.dp))
                    .padding(horizontal = 8.dp, vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(Icons.Rounded.Star, contentDescription = null, tint = CinemaGold, modifier = Modifier.size(13.dp))
                Spacer(modifier = Modifier.width(3.dp))
                Text(
                    text = rating,
                    style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold, fontSize = 12.sp),
                    color = TextPrimary
                )
            }
        }
        chips.forEach { c ->
            Box(
                modifier = Modifier
                    .glassBubble(RoundedCornerShape(8.dp))
                    .padding(horizontal = 8.dp, vertical = 4.dp)
            ) {
                Text(
                    text = c,
                    style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold, fontSize = 12.sp),
                    color = TextPrimary,
                    maxLines = 1
                )
            }
        }
    }
}
