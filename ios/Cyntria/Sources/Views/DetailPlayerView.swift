import SwiftUI

struct DetailPlayerView: View {
    @ObservedObject var store: CyntriaStore
    @ObservedObject var library: LocalLibraryStore
    @ObservedObject var theme: ThemeManager

    var body: some View {
        let p = theme.palette
        let item = store.mediaDetail?.item ?? store.selectedMedia

        ZStack {
            p.background.ignoresSafeArea()

            if let item {
                VStack(spacing: 0) {
                    playerTopSection(item: item, palette: p)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            titleAndActionRow(item: item, palette: p)
                            streamAndSubtitleBar(item: item, palette: p)
                            dubSwitcherBar(palette: p)
                            seasonsAndEpisodesSection(palette: p)
                            synopsisAndCastSection(palette: p)
                            relatedSection(palette: p)
                        }
                        .padding(16)
                        .padding(.bottom, 40)
                    }
                }
            }
        }
        .sheet(item: Binding(
            get: { store.activeStaffDetail.map { StaffSheetItem(detail: $0) } },
            set: { if $0 == nil { store.activeStaffDetail = nil } }
        )) { sheet in
            staffDetailSheet(sheet.detail, palette: p)
        }
    }

    @ViewBuilder
    private func playerTopSection(item: MediaItem, palette p: CyntriaPalette) -> some View {
        ZStack(alignment: .topLeading) {
            if let stream = store.selectedStream, let url = URL(string: stream.url) {
                CyntriaAVPlayerContainer(
                    url: url,
                    headers: stream.headers,
                    startSeconds: store.resumePositionSeconds,
                    subtitleCues: store.subtitleCues,
                    onProgress: { pos, dur in
                        if item.source != "livetv" && item.source != "sports" {
                            library.updateHistory(
                                item: item,
                                season: store.selectedSeason,
                                episode: store.selectedEpisode,
                                positionSeconds: pos,
                                durationSeconds: dur
                            )
                        }
                    },
                    onFailure: { failedUrl in
                        store.fallbackNextStream(failedUrl: failedUrl)
                    }
                )
                .frame(height: 245)
                .background(Color.black)
            } else {
                ZStack {
                    CachedAsyncImage(urlString: item.backdropUrl.isEmpty ? item.posterUrl : item.backdropUrl)
                        .frame(height: 245)
                        .clipped()
                    Color.black.opacity(0.55)
                    if store.streamLoading {
                        VStack(spacing: 8) {
                            ProgressView().tint(p.accent)
                            Text("Resolving HD stream...")
                                .font(.caption.bold())
                                .foregroundColor(.white)
                        }
                    } else if let err = store.streamError {
                        VStack(spacing: 10) {
                            Text(err)
                                .font(.caption.bold())
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 20)
                            Button("Retry") {
                                Task {
                                    await store.resolveStreams(
                                        for: item,
                                        isMovie: store.isMovie,
                                        se: store.selectedSeason,
                                        ep: store.selectedEpisode
                                    )
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(p.accent)
                        }
                    }
                }
                .frame(height: 245)
            }

            HStack {
                Button {
                    store.miniPlayerMode = true
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Circle())
                }
                Spacer()
                Button {
                    store.closeDetail()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Circle())
                }
            }
            .padding(12)
        }
    }

    private func titleAndActionRow(item: MediaItem, palette p: CyntriaPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(item.title)
                .font(.system(size: 21, weight: .black))
                .foregroundColor(p.textPrimary)

            HStack(spacing: 8) {
                Text(item.mediaType.label)
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(p.accentSoft)
                    .foregroundColor(p.accent)
                    .cornerRadius(6)
                if !item.year.isEmpty {
                    Text(item.year).font(.caption).foregroundColor(p.textSecondary)
                }
                if !item.rating.isEmpty {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill").foregroundColor(.yellow)
                        Text(item.rating).foregroundColor(p.textPrimary)
                    }
                    .font(.caption.bold())
                }
                if let dur = store.mediaDetail?.durationText, !dur.isEmpty {
                    Text("• \(dur)").font(.caption).foregroundColor(p.textSecondary)
                }
            }

            HStack(spacing: 10) {
                Button {
                    library.toggleWatchlist(item)
                } label: {
                    let saved = library.isInWatchlist(item)
                    Label(saved ? "In List" : "My List", systemImage: saved ? "checkmark" : "plus")
                        .font(.caption.bold())
                        .foregroundColor(saved ? .white : p.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(saved ? p.accent : p.chipBg)
                        .cornerRadius(14)
                }

                if item.source != "livetv" && item.source != "sports" {
                    Button {
                        library.toggleReminder(item)
                    } label: {
                        let rem = library.isReminded(item)
                        Label(rem ? "Reminded" : "Remind", systemImage: rem ? "bell.fill" : "bell")
                            .font(.caption.bold())
                            .foregroundColor(p.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(p.chipBg)
                            .cornerRadius(14)
                    }
                }

                if let stream = store.selectedStream,
                   !stream.url.contains(".m3u8"),
                   item.source != "livetv" {
                    Button {
                        library.startDownload(
                            item: item,
                            stream: stream,
                            season: store.isMovie ? nil : store.selectedSeason,
                            episode: store.isMovie ? nil : store.selectedEpisode
                        )
                    } label: {
                        Label("Download", systemImage: "arrow.down.circle.fill")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(p.accentDark)
                            .cornerRadius(14)
                    }
                }

                if let stream = store.selectedStream, let url = URL(string: stream.url) {
                    ShareLink(item: url) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.caption.bold())
                            .foregroundColor(p.textPrimary)
                            .padding(8)
                            .background(p.chipBg)
                            .clipShape(Circle())
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func streamAndSubtitleBar(item: MediaItem, palette p: CyntriaPalette) -> some View {
        if !store.streams.isEmpty || !store.captions.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                if !store.streams.isEmpty {
                    Text("Streams & Quality")
                        .font(.caption.bold())
                        .foregroundColor(p.textSecondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(store.streams) { s in
                                let active = store.selectedStream?.id == s.id
                                Button {
                                    store.selectStream(s)
                                } label: {
                                    Text(s.label.isEmpty ? s.quality : s.label)
                                        .font(.caption.bold())
                                        .foregroundColor(active ? .white : p.textPrimary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(active ? p.accent : p.chipBg)
                                        .cornerRadius(12)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if !store.captions.isEmpty {
                    HStack {
                        Text("Subtitles")
                            .font(.caption.bold())
                            .foregroundColor(p.textSecondary)
                        Spacer()
                        Menu {
                            Button("Off") { store.selectCaption(nil) }
                            ForEach(store.captions) { cap in
                                Button(cap.label) { store.selectCaption(cap) }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "captions.bubble")
                                Text(store.selectedCaption?.label ?? "Off")
                            }
                            .font(.caption.bold())
                            .foregroundColor(p.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .liquidGlass(p, cornerRadius: 10)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func dubSwitcherBar(palette p: CyntriaPalette) -> some View {
        if let dubs = store.mediaDetail?.dubVersions, dubs.count > 1 {
            VStack(alignment: .leading, spacing: 8) {
                Text("Audio Language Versions")
                    .font(.caption.bold())
                    .foregroundColor(p.textSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(dubs) { dub in
                            let current = dub.subjectId == store.mediaDetail?.item.id
                            Button {
                                store.switchDub(dub)
                            } label: {
                                Text(dub.label)
                                    .font(.caption.bold())
                                    .foregroundColor(current ? .white : p.textPrimary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(current ? p.accentDark : p.chipBg)
                                    .cornerRadius(12)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func seasonsAndEpisodesSection(palette p: CyntriaPalette) -> some View {
        if let seasons = store.mediaDetail?.seasons, !seasons.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Episodes")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(p.textPrimary)
                    Spacer()
                    if seasons.count > 1 {
                        Menu {
                            ForEach(seasons) { se in
                                Button(se.title) {
                                    store.selectEpisode(season: se.seasonNumber, episode: se.episodes.first?.episode ?? 1)
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text("Season \(store.selectedSeason)")
                                Image(systemName: "chevron.down").font(.caption2)
                            }
                            .font(.caption.bold())
                            .foregroundColor(p.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .liquidGlass(p, cornerRadius: 10)
                        }
                    }
                }

                let activeSeason = seasons.first(where: { $0.seasonNumber == store.selectedSeason }) ?? seasons[0]
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(activeSeason.episodes) { ep in
                            let active = ep.season == store.selectedSeason && ep.episode == store.selectedEpisode
                            Button {
                                store.selectEpisode(season: ep.season, episode: ep.episode)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Ep \(ep.episode)")
                                        .font(.caption.bold())
                                        .foregroundColor(active ? .white : p.textPrimary)
                                    Text(ep.title)
                                        .font(.caption2)
                                        .foregroundColor(active ? .white.opacity(0.85) : p.textSecondary)
                                        .lineLimit(1)
                                }
                                .frame(width: 94, alignment: .leading)
                                .padding(10)
                                .background(active ? p.accent : p.chipBg)
                                .cornerRadius(12)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func synopsisAndCastSection(palette p: CyntriaPalette) -> some View {
        if let detail = store.mediaDetail {
            if !detail.synopsis.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Overview")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(p.textPrimary)
                    Text(detail.synopsis)
                        .font(.subheadline)
                        .foregroundColor(p.textSecondary)
                }
            }

            if !detail.cast.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Cast & Crew")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(p.textPrimary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(detail.cast) { member in
                                Button {
                                    store.openStaff(member)
                                } label: {
                                    VStack(spacing: 6) {
                                        CachedAsyncImage(urlString: member.avatarUrl)
                                            .frame(width: 60, height: 60)
                                            .clipShape(Circle())
                                        Text(member.name)
                                            .font(.caption2.bold())
                                            .foregroundColor(p.textPrimary)
                                            .lineLimit(1)
                                        if !member.role.isEmpty {
                                            Text(member.role)
                                                .font(.system(size: 10))
                                                .foregroundColor(p.textMuted)
                                                .lineLimit(1)
                                        }
                                    }
                                    .frame(width: 76)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func relatedSection(palette p: CyntriaPalette) -> some View {
        if let related = store.mediaDetail?.related, !related.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("More Like This")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(p.textPrimary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(related) { rel in
                            PosterCard(item: rel, palette: p, width: 112) {
                                store.openMediaDetail(rel)
                            }
                        }
                    }
                }
            }
        }
    }

    private func staffDetailSheet(_ detail: StaffDetail, palette p: CyntriaPalette) -> some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        CachedAsyncImage(urlString: detail.member.avatarUrl)
                            .frame(width: 68, height: 68)
                            .clipShape(Circle())
                        VStack(alignment: .leading, spacing: 4) {
                            Text(detail.member.name)
                                .font(.title3.bold())
                                .foregroundColor(p.textPrimary)
                            if !detail.member.role.isEmpty {
                                Text(detail.member.role)
                                    .font(.caption)
                                    .foregroundColor(p.textSecondary)
                            }
                        }
                    }
                    if !detail.bio.isEmpty {
                        Text(detail.bio)
                            .font(.subheadline)
                            .foregroundColor(p.textSecondary)
                    }
                    let cols = [GridItem(.adaptive(minimum: 108), spacing: 12)]
                    LazyVGrid(columns: cols, spacing: 14) {
                        ForEach(detail.works) { work in
                            PosterCard(item: work, palette: p, width: 104) {
                                store.activeStaffDetail = nil
                                store.openMediaDetail(work)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(p.background)
            .navigationTitle(detail.member.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") { store.activeStaffDetail = nil }
                }
            }
        }
    }
}

private struct StaffSheetItem: Identifiable {
    let id = UUID()
    let detail: StaffDetail
}
