import SwiftUI

struct ExploreView: View {
    @ObservedObject var store: CyntriaStore
    @ObservedObject var library: LocalLibraryStore
    @ObservedObject var theme: ThemeManager

    var body: some View {
        let p = theme.palette
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                searchHeader(p)

                if !store.suggestions.isEmpty {
                    suggestionsBox(p)
                } else if store.searchQuery.isEmpty {
                    if !library.searchHistory.isEmpty {
                        chipSection(title: "Recent Searches", items: library.searchHistory, palette: p) { q in
                            store.executeSearch(q)
                        }
                    }
                    if !store.hotSearches.isEmpty {
                        chipSection(title: "Trending Searches", items: store.hotSearches, palette: p) { q in
                            store.executeSearch(q)
                        }
                    }
                }

                platformsRow(p)
                filtersRow(p)

                HStack {
                    Text(store.exploreTitle)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(p.textPrimary)
                    Spacer()
                    if store.selectedPlatform != nil || !store.searchQuery.isEmpty {
                        Button("Reset") {
                            store.searchQuery = ""
                            store.suggestions = []
                            store.selectPlatform(nil, label: "Discover Catalog")
                        }
                        .font(.caption.bold())
                        .foregroundColor(p.accent)
                    }
                }
                .padding(.horizontal, 16)

                if store.exploreLoading && store.exploreItems.isEmpty {
                    ProgressView().tint(p.accent)
                        .frame(maxWidth: .infinity, minHeight: 220)
                } else if store.exploreItems.isEmpty {
                    Text("No results found. Try another keyword or filter.")
                        .font(.subheadline)
                        .foregroundColor(p.textSecondary)
                        .padding(24)
                } else {
                    let cols = [GridItem(.adaptive(minimum: 112), spacing: 12)]
                    LazyVGrid(columns: cols, spacing: 14) {
                        ForEach(store.exploreItems) { item in
                            PosterCard(item: item, palette: p, width: 110) {
                                store.openMediaDetail(item)
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    if store.exploreCanLoadMore {
                        Button {
                            Task { await store.loadExploreCatalog(reset: false) }
                        } label: {
                            Text("Load More")
                                .font(.subheadline.bold())
                                .foregroundColor(p.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .liquidGlass(p, cornerRadius: 14)
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
            .padding(.bottom, 100)
        }
        .refreshable {
            await store.loadExploreCatalog(reset: true)
        }
    }

    private func searchHeader(_ p: CyntriaPalette) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(p.textMuted)
                TextField("Search movies, series, anime, drama...", text: Binding(
                    get: { store.searchQuery },
                    set: { store.updateSearchQuery($0) }
                ))
                .foregroundColor(p.textPrimary)
                .submitLabel(.search)
                .onSubmit { store.executeSearch() }

                if !store.searchQuery.isEmpty {
                    Button {
                        store.searchQuery = ""
                        store.suggestions = []
                        Task { await store.loadExploreCatalog(reset: true) }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(p.textMuted)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .liquidGlass(p, cornerRadius: 16)

            Button("Go") {
                store.executeSearch()
            }
            .font(.subheadline.bold())
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(p.accent)
            .cornerRadius(14)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    private func suggestionsBox(_ p: CyntriaPalette) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(store.suggestions, id: \.self) { s in
                Button {
                    store.executeSearch(s)
                } label: {
                    HStack {
                        Image(systemName: "magnifyingglass").font(.caption).foregroundColor(p.textMuted)
                        Text(s).foregroundColor(p.textPrimary).font(.subheadline)
                        Spacer()
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                }
                .buttonStyle(.plain)
            }
        }
        .liquidGlass(p, cornerRadius: 14)
        .padding(.horizontal, 16)
    }

    private func chipSection(title: String, items: [String], palette p: CyntriaPalette, onTap: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.bold())
                .foregroundColor(p.textSecondary)
                .padding(.horizontal, 16)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(items, id: \.self) { item in
                        Button { onTap(item) } label: {
                            Text(item)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(p.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(p.chipBg)
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(p.chipBorder, lineWidth: 1))
                                .cornerRadius(14)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private func platformsRow(_ p: CyntriaPalette) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("OTT Platforms")
                .font(.caption.bold())
                .foregroundColor(p.textSecondary)
                .padding(.horizontal, 16)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.filterOptions.platforms, id: \.0) { key, label in
                        let active = store.selectedPlatform == key
                        Button {
                            store.selectPlatform(active ? nil : key, label: active ? "Discover Catalog" : label)
                        } label: {
                            Text(label)
                                .font(.caption.bold())
                                .foregroundColor(active ? .white : p.textPrimary)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 8)
                                .background(active ? p.accent : p.chipBg)
                                .cornerRadius(14)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private func filtersRow(_ p: CyntriaPalette) -> some View {
        HStack(spacing: 10) {
            Menu {
                ForEach(store.filterOptions.categories, id: \.0) { key, lbl in
                    Button(lbl) { store.updateExploreFilter(category: key) }
                }
            } label: {
                filterPill(store.filterOptions.categories.first(where: { $0.0 == store.selectedExploreCategory })?.1 ?? "Movies", palette: p)
            }

            Menu {
                Button("All") { store.updateExploreFilter(genre: "All") }
                ForEach(store.filterOptions.genres, id: \.self) { g in
                    Button(g) { store.updateExploreFilter(genre: g) }
                }
            } label: {
                filterPill("Genre: \(store.selectedGenre)", palette: p)
            }

            Menu {
                Button("All") { store.updateExploreFilter(year: "All") }
                ForEach(store.filterOptions.years, id: \.self) { y in
                    Button(y) { store.updateExploreFilter(year: y) }
                }
            } label: {
                filterPill("Year: \(store.selectedYear)", palette: p)
            }
        }
        .padding(.horizontal, 16)
    }

    private func filterPill(_ text: String, palette p: CyntriaPalette) -> some View {
        HStack(spacing: 4) {
            Text(text).lineLimit(1)
            Image(systemName: "chevron.down").font(.caption2)
        }
        .font(.caption.bold())
        .foregroundColor(p.textPrimary)
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .liquidGlass(p, cornerRadius: 12)
    }
}
