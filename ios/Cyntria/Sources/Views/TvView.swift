import SwiftUI

struct TvView: View {
    @ObservedObject var store: CyntriaStore
    @ObservedObject var theme: ThemeManager

    @State private var selectedGroup = "All"
    @State private var searchText = ""

    private var filteredChannels: [TvChannel] {
        store.tvChannels.filter { ch in
            let matchesGroup = selectedGroup == "All" || ch.group == selectedGroup || ch.tags.contains(selectedGroup)
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = q.isEmpty
                || ch.name.localizedCaseInsensitiveContains(q)
                || ch.group.localizedCaseInsensitiveContains(q)
            return matchesGroup && matchesSearch
        }
    }

    var body: some View {
        let p = theme.palette
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Live TV")
                            .font(.system(size: 22, weight: .black))
                            .foregroundColor(p.textPrimary)
                        Text("\(filteredChannels.count) channels live")
                            .font(.caption)
                            .foregroundColor(p.textSecondary)
                    }
                    Spacer()
                    Button {
                        Task {
                            store.tvLoading = true
                            let list = await TvChannelsService.shared.load(force: true)
                            store.tvChannels = list
                            store.tvLoading = false
                            let withLogos = await TvChannelsService.shared.withLogos(list)
                            store.tvChannels = withLogos
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(p.textPrimary)
                            .frame(width: 38, height: 38)
                            .liquidGlass(p, cornerRadius: 14)
                    }
                }

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(p.textMuted)
                    TextField("Search channels...", text: $searchText)
                        .foregroundColor(p.textPrimary)
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(p.textMuted)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .liquidGlass(p, cornerRadius: 14)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(TvChannelsService.groups, id: \.self) { grp in
                            let active = selectedGroup == grp
                            Button {
                                selectedGroup = grp
                            } label: {
                                Text(grp)
                                    .font(.caption.bold())
                                    .foregroundColor(active ? .white : p.textSecondary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 7)
                                    .background(active ? p.accent : p.chipBg)
                                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(active ? Color.clear : p.chipBorder, lineWidth: 1))
                                    .cornerRadius(16)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 10)

            if store.tvLoading && store.tvChannels.isEmpty {
                Spacer()
                ProgressView("Loading Live TV...")
                    .tint(p.accent)
                    .foregroundColor(p.textSecondary)
                Spacer()
            } else if filteredChannels.isEmpty {
                Spacer()
                Text("No channels matched your filter.")
                    .foregroundColor(p.textSecondary)
                Spacer()
            } else {
                ScrollView {
                    let cols = [GridItem(.adaptive(minimum: 150), spacing: 12)]
                    LazyVGrid(columns: cols, spacing: 12) {
                        ForEach(filteredChannels) { ch in
                            Button {
                                store.openTvChannel(ch)
                            } label: {
                                VStack(spacing: 10) {
                                    ZStack(alignment: .topTrailing) {
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(Color.white.opacity(0.06))
                                            .frame(height: 80)

                                        if !ch.logo.isEmpty {
                                            CachedAsyncImage(urlString: ch.logo, contentMode: .fit)
                                                .frame(height: 62)
                                                .padding(8)
                                                .frame(maxWidth: .infinity)
                                        } else {
                                            Image(systemName: "tv.fill")
                                                .font(.title2)
                                                .foregroundColor(p.accent.opacity(0.7))
                                                .frame(maxWidth: .infinity, minHeight: 80)
                                        }

                                        Text("LIVE")
                                            .font(.system(size: 9, weight: .black))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.red)
                                            .cornerRadius(5)
                                            .padding(6)
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ch.name)
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(p.textPrimary)
                                            .lineLimit(1)
                                        HStack {
                                            Text(ch.group)
                                                .font(.system(size: 11))
                                                .foregroundColor(p.textSecondary)
                                            Spacer()
                                            Text("\(ch.sources.count) src")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundColor(p.accent)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(10)
                                .liquidGlass(p, cornerRadius: 16)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 100)
                }
            }
        }
        .task {
            await store.ensureTvLoaded()
        }
    }
}
