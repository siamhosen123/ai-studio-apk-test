import SwiftUI

struct DownloadsView: View {
    @ObservedObject var store: CyntriaStore
    @ObservedObject var library: LocalLibraryStore
    @ObservedObject var theme: ThemeManager

    var body: some View {
        let p = theme.palette
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Offline Downloads")
                    .font(.system(size: 22, weight: .black))
                    .foregroundColor(p.textPrimary)
                    .padding(.top, 10)

                if !library.activeDownloads.isEmpty {
                    Text("Downloading")
                        .font(.caption.bold())
                        .foregroundColor(p.textSecondary)
                    ForEach(library.activeDownloads) { task in
                        HStack(spacing: 12) {
                            ProgressView().tint(p.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(task.title)
                                    .font(.subheadline.bold())
                                    .foregroundColor(p.textPrimary)
                                Text("Downloading \(task.quality)...")
                                    .font(.caption)
                                    .foregroundColor(p.textSecondary)
                            }
                            Spacer()
                        }
                        .padding(12)
                        .liquidGlass(p, cornerRadius: 14)
                    }
                }

                if library.downloads.isEmpty && library.activeDownloads.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "arrow.down.circle")
                            .font(.system(size: 44))
                            .foregroundColor(p.accent.opacity(0.6))
                        Text("No offline videos saved yet")
                            .font(.headline)
                            .foregroundColor(p.textPrimary)
                        Text("Open any movie or series and tap Download on MP4 streams to save locally for offline playback.")
                            .font(.caption)
                            .foregroundColor(p.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(32)
                    .liquidGlass(p, cornerRadius: 18)
                } else {
                    ForEach(library.downloads) { item in
                        HStack(spacing: 12) {
                            CachedAsyncImage(urlString: item.posterUrl)
                                .frame(width: 64, height: 92)
                                .cornerRadius(10)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title)
                                    .font(.subheadline.bold())
                                    .foregroundColor(p.textPrimary)
                                    .lineLimit(2)
                                HStack(spacing: 6) {
                                    Text(item.quality)
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(p.accentSoft)
                                        .foregroundColor(p.accent)
                                        .cornerRadius(5)
                                    if let se = item.season, let ep = item.episode {
                                        Text("S\(se) E\(ep)")
                                            .font(.caption2)
                                            .foregroundColor(p.textSecondary)
                                    }
                                    Text(ByteCountFormatter.string(fromByteCount: item.fileSizeBytes, countStyle: .file))
                                        .font(.caption2)
                                        .foregroundColor(p.textMuted)
                                }
                                HStack(spacing: 10) {
                                    Button {
                                        store.offlineVideo = item
                                    } label: {
                                        Label("Play", systemImage: "play.fill")
                                            .font(.caption.bold())
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(p.accent)
                                            .cornerRadius(10)
                                    }
                                    Button {
                                        library.deleteDownload(item)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.caption.bold())
                                            .foregroundColor(.red)
                                            .padding(7)
                                            .background(Color.red.opacity(0.14))
                                            .clipShape(Circle())
                                    }
                                }
                                .padding(.top, 2)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .liquidGlass(p, cornerRadius: 16)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
    }
}

struct ProfileView: View {
    @ObservedObject var store: CyntriaStore
    @ObservedObject var library: LocalLibraryStore
    @ObservedObject var theme: ThemeManager
    @ObservedObject var remoteConfig = RemoteConsoleService.shared

    @State private var selectedLibraryTab = 0
    @State private var apiStatus: ApiStatusInfo?
    @State private var pinging = false
    @State private var showPinPrompt = false
    @State private var pinInput = ""
    @State private var pinError = ""
    @State private var showAdultCatalog = false
    @State private var cacheClearedNotice = false

    var body: some View {
        let p = theme.palette
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Image("CyntriaLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                        .cornerRadius(12)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Cyntria iOS")
                            .font(.system(size: 20, weight: .black))
                            .foregroundColor(p.textPrimary)
                        Text("Streaming • Live TV • Offline Library")
                            .font(.caption)
                            .foregroundColor(p.textSecondary)
                    }
                    Spacer()
                }
                .padding(.top, 10)

                if let ann = remoteConfig.config?.announcement, ann.enabled, !ann.title.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(ann.title)
                            .font(.subheadline.bold())
                            .foregroundColor(p.accent)
                        if !ann.message.isEmpty {
                            Text(ann.message)
                                .font(.caption)
                                .foregroundColor(p.textSecondary)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .liquidGlass(p, cornerRadius: 16)
                }

                librarySection(p)
                themeSection(p)
                preferencesSection(p)
                diagnosticsSection(p)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .sheet(isPresented: $showPinPrompt) {
            pinSheet(p)
        }
        .sheet(isPresented: $showAdultCatalog) {
            AdultCatalogSheet(store: store, palette: p)
        }
    }

    private func librarySection(_ p: CyntriaPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Library", selection: $selectedLibraryTab) {
                Text("My List (\(library.watchlist.count))").tag(0)
                Text("History (\(library.history.count))").tag(1)
                Text("Reminders (\(library.reminders.count))").tag(2)
            }
            .pickerStyle(.segmented)

            if selectedLibraryTab == 0 {
                mediaRowOrEmpty(library.watchlist, empty: "Your My List is empty.", palette: p)
            } else if selectedLibraryTab == 1 {
                if library.history.isEmpty {
                    Text("No watch history yet.")
                        .font(.caption)
                        .foregroundColor(p.textSecondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(library.history) { entry in
                                PosterCard(item: entry.item, palette: p, width: 112) {
                                    store.openMediaDetail(
                                        entry.item,
                                        season: entry.season,
                                        episode: entry.episode,
                                        resumeSeconds: entry.positionSeconds
                                    )
                                }
                            }
                        }
                    }
                    Button("Clear Watch History") {
                        library.clearHistory()
                    }
                    .font(.caption.bold())
                    .foregroundColor(.red)
                }
            } else {
                mediaRowOrEmpty(library.reminders, empty: "No upcoming reminders saved.", palette: p)
            }
        }
        .padding(14)
        .liquidGlass(p, cornerRadius: 16)
    }

    @ViewBuilder
    private func mediaRowOrEmpty(_ items: [MediaItem], empty: String, palette p: CyntriaPalette) -> some View {
        if items.isEmpty {
            Text(empty)
                .font(.caption)
                .foregroundColor(p.textSecondary)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(items) { item in
                        PosterCard(item: item, palette: p, width: 112) {
                            store.openMediaDetail(item)
                        }
                    }
                }
            }
        }
    }

    private func themeSection(_ p: CyntriaPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Theme Palette")
                .font(.subheadline.bold())
                .foregroundColor(p.textPrimary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(CyntriaPalettes.all) { pal in
                        let selected = theme.selectedIndex == pal.id
                        Button {
                            theme.selectedIndex = pal.id
                        } label: {
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(LinearGradient(colors: [pal.accent, pal.accentDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 28, height: 28)
                                    .overlay(Circle().stroke(selected ? Color.white : Color.clear, lineWidth: 2))
                                Text(pal.name)
                                    .font(.caption2.bold())
                                    .foregroundColor(selected ? pal.accent : p.textSecondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(p.chipBg)
                            .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .liquidGlass(p, cornerRadius: 16)
    }

    private func preferencesSection(_ p: CyntriaPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Playback & Content Settings")
                .font(.subheadline.bold())
                .foregroundColor(p.textPrimary)

            HStack {
                Text("Default Server")
                    .font(.subheadline)
                    .foregroundColor(p.textSecondary)
                Spacer()
                Menu {
                    ForEach(ContentSource.allCases) { src in
                        Button(src.label) { store.updateSource(src) }
                    }
                } label: {
                    Text(store.selectedSource.label)
                        .font(.caption.bold())
                        .foregroundColor(p.accent)
                }
            }

            HStack {
                Text("Catalog Language")
                    .font(.subheadline)
                    .foregroundColor(p.textSecondary)
                Spacer()
                Menu {
                    ForEach(ContentLanguage.allCases) { lang in
                        Button(lang.label) { store.updateLanguage(lang) }
                    }
                } label: {
                    Text(store.selectedLanguage.label)
                        .font(.caption.bold())
                        .foregroundColor(p.accent)
                }
            }

            Toggle(isOn: Binding(
                get: { store.safeMode },
                set: { store.updateSafeMode($0) }
            )) {
                Text("Family Safe Mode")
                    .font(.subheadline)
                    .foregroundColor(p.textSecondary)
            }
            .tint(p.accent)

            Button {
                pinInput = ""
                pinError = ""
                showPinPrompt = true
            } label: {
                HStack {
                    Image(systemName: "lock.shield.fill")
                        .foregroundColor(p.accent)
                    Text(store.adultPin.isEmpty ? "Set PIN & Open 18+ Vault" : "Unlock 18+ Vault")
                        .font(.subheadline.bold())
                        .foregroundColor(p.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundColor(p.textMuted)
                }
                .padding(.vertical, 4)
            }
        }
        .padding(14)
        .liquidGlass(p, cornerRadius: 16)
    }

    private func diagnosticsSection(_ p: CyntriaPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Diagnostics")
                .font(.subheadline.bold())
                .foregroundColor(p.textPrimary)

            HStack {
                Button {
                    pinging = true
                    Task {
                        apiStatus = await MovieBoxDirectClient.shared.ping()
                        pinging = false
                    }
                } label: {
                    Label(pinging ? "Checking..." : "Test Upstream Ping", systemImage: "antenna.radiowaves.left.and.right")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(p.accent)
                        .cornerRadius(10)
                }
                Spacer()
                if let status = apiStatus {
                    Text(status.isOnline ? "Online • \(status.latencyMs)ms" : "Offline")
                        .font(.caption.bold())
                        .foregroundColor(status.isOnline ? .green : .red)
                }
            }

            HStack {
                Button {
                    URLCache.shared.removeAllCachedResponses()
                    cacheClearedNotice = true
                } label: {
                    Label("Clear Image Cache", systemImage: "trash.slash")
                        .font(.caption.bold())
                        .foregroundColor(p.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(p.chipBg)
                        .cornerRadius(10)
                }
                if cacheClearedNotice {
                    Text("Cleared")
                        .font(.caption.bold())
                        .foregroundColor(p.accent)
                }
            }
        }
        .padding(14)
        .liquidGlass(p, cornerRadius: 16)
    }

    private func pinSheet(_ p: CyntriaPalette) -> some View {
        NavigationView {
            VStack(spacing: 16) {
                Text(store.adultPin.isEmpty ? "Create a 4-digit Vault PIN" : "Enter your 4-digit Vault PIN")
                    .font(.headline)
                    .foregroundColor(p.textPrimary)

                SecureField("4-digit PIN", text: $pinInput)
                    .keyboardType(.numberPad)
                    .padding(12)
                    .liquidGlass(p, cornerRadius: 12)

                if !pinError.isEmpty {
                    Text(pinError)
                        .font(.caption)
                        .foregroundColor(.red)
                }

                Button(store.adultPin.isEmpty ? "Save PIN & Open" : "Unlock") {
                    let clean = pinInput.trimmingCharacters(in: .whitespacesAndNewlines)
                    if store.adultPin.isEmpty {
                        if clean.count < 4 {
                            pinError = "Please enter at least 4 digits."
                        } else {
                            store.adultPin = clean
                            showPinPrompt = false
                            showAdultCatalog = true
                        }
                    } else if clean == store.adultPin {
                        showPinPrompt = false
                        showAdultCatalog = true
                    } else {
                        pinError = "Incorrect PIN."
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(p.accent)
                Spacer()
            }
            .padding(24)
            .background(p.background)
            .navigationTitle("18+ PIN Lock")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") { showPinPrompt = false }
                }
            }
        }
    }
}

private struct AdultCatalogSheet: View {
    @ObservedObject var store: CyntriaStore
    let palette: CyntriaPalette
    @Environment(\.dismiss) private var dismiss

    @State private var items: [MediaItem] = []
    @State private var loading = true

    var body: some View {
        NavigationView {
            ScrollView {
                if loading {
                    ProgressView("Loading 18+ Catalog...")
                        .tint(palette.accent)
                        .padding(40)
                } else {
                    let cols = [GridItem(.adaptive(minimum: 112), spacing: 12)]
                    LazyVGrid(columns: cols, spacing: 14) {
                        ForEach(items) { item in
                            PosterCard(item: item, palette: palette, width: 110) {
                                dismiss()
                                store.openMediaDetail(item)
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .background(palette.background)
            .navigationTitle("18+ Vault")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                async let d1 = (try? await MovieBoxDirectClient.shared.search(keyword: "18+", page: 1, lang: store.selectedLanguage.rawValue, safeMode: false)) ?? []
                async let d2 = Server2Client.shared.search(query: "18+")
                let combined = await (d1 + d2)
                var seen = Set<String>()
                items = combined.filter { seen.insert("\($0.source):\($0.id)").inserted }
                loading = false
            }
        }
    }
}
