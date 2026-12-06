import { CYNTRIA_PALETTES, applyPalette } from "./themes.js";
import {
  CyntriaApi,
  LibraryStore,
  WORLD_COUNTRIES,
  posterUrl,
  proxiedUrl,
  getProxyBase,
  setProxyBase
} from "./api.js";
import { TV_GROUPS, loadTvChannels, attachTvLogos } from "./tv.js";
import { attachStreamToVideo, destroyPlayer, loadSubtitlesIntoOverlay } from "./player.js";

const OTT_PLATFORMS = ["Netflix", "PrimeVideo", "Disney", "AppleTV", "Hoichoi", "Zee5", "Viu", "Hulu", "chorki", "Showmax"];
const LANGUAGES = [
  { code: "en", label: "English" },
  { code: "bn", label: "Bangla" },
  { code: "hi", label: "Hindi" },
  { code: "ar", label: "Arabic" },
  { code: "fr", label: "French" },
  { code: "id", label: "Indonesian" },
  { code: "ur", label: "Urdu" }
];

const SVG = {
  play: `<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><polygon points="6 4 20 12 6 20 6 4"/></svg>`,
  playBig: `<svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor"><polygon points="6 4 20 12 6 20 6 4"/></svg>`,
  pause: `<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><rect x="6" y="4" width="4" height="16"/><rect x="14" y="4" width="4" height="16"/></svg>`,
  plus: `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4"><path d="M12 5v14M5 12h14"/></svg>`,
  check: `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5"><polyline points="20 6 9 17 4 12"/></svg>`,
  left: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4"><path d="m15 18-6-6 6-6"/></svg>`,
  right: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4"><path d="m9 18 6-6-6-6"/></svg>`,
  volOn: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polygon points="11 5 6 9 2 9 2 15 6 15 11 19 11 5"/><path d="M15.54 8.46a5 5 0 0 1 0 7.07"/><path d="M19.07 4.93a10 10 0 0 1 0 14.14"/></svg>`,
  volOff: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polygon points="11 5 6 9 2 9 2 15 6 15 11 19 11 5"/><line x1="22" y1="9" x2="16" y2="15"/><line x1="16" y1="9" x2="22" y2="15"/></svg>`,
  dl: `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.3"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/></svg>`
};

const esc = (v = "") =>
  String(v)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");

const safeHttp = (u = "") => {
  const s = String(u || "").trim();
  return s.startsWith("https://") || s.startsWith("http://") || s.startsWith("/assets/") || s.startsWith("/api/") ? esc(s) : "";
};

const readLs = (k, def) => {
  const v = localStorage.getItem(k);
  return v === null ? def : v;
};

const state = {
  nav: "home", // home | movies | series | anime | world | tv | shorts | profile
  themeIdx: Number(readLs("cyntria_theme_idx", "0")) || 0,
  lang: readLs("cyntria_lang", "en"),
  safeMode: readLs("cyntria_safe_mode", "true") !== "false",
  vaultUnlocked: false,
  remoteConfig: null,
  announcementDismissed: false,
  installPrompt: null,

  // Home
  heroIdx: 0,
  heroTimer: null,
  homeFeed: null,
  homeLoading: true,

  // World Cinema / Movies / Series / Anime / Search
  searchQuery: "",
  suggestions: [],
  exploreMeta: { hotSearches: [], genres: [], years: [] },
  browseCategory: "movies",
  browseGenre: "All",
  browseYear: "All",
  browseCountry: "All",
  browsePlatform: null,
  exploreItems: [],
  explorePage: 1,
  exploreLoading: false,

  // Live TV
  tvChannels: [],
  tvGroup: "All",
  tvQuery: "",
  tvLoading: false,

  // Shorts
  reels: [],
  reelsPage: 1,
  reelsLoading: false,
  reelsMuted: true,
  reelsObserver: null,

  // Profile
  profileSegment: "watchlist",
  pingResult: null,

  // Player / Detail modal
  modal: null
};

const $ = (id) => document.getElementById(id);

// Fallback image handler: if proxied image fails, try direct once; if both fail, show clean typography poster card
window.__cyntriaImgErr = (imgEl) => {
  const direct = imgEl.dataset.direct;
  if (direct && !imgEl.dataset.triedDirect) {
    imgEl.dataset.triedDirect = "1";
    imgEl.src = direct;
    return;
  }
  imgEl.style.display = "none";
  const fb = imgEl.parentElement?.querySelector(".poster-fallback");
  if (fb) fb.classList.remove("hidden");
};

let toastTimer = null;
function showToast(msg) {
  const el = $("toast");
  if (!el) return;
  el.textContent = msg;
  el.classList.remove("hidden");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.add("hidden"), 2500);
}

function registerServiceWorker() {
  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.register("/sw.js").catch(() => {});
  }
  window.addEventListener("beforeinstallprompt", (e) => {
    e.preventDefault();
    state.installPrompt = e;
    if (state.nav === "profile") render();
  });
}

function setTheme(idx) {
  state.themeIdx = ((idx % CYNTRIA_PALETTES.length) + CYNTRIA_PALETTES.length) % CYNTRIA_PALETTES.length;
  localStorage.setItem("cyntria_theme_idx", String(state.themeIdx));
  const p = applyPalette(state.themeIdx);
  showToast(`Theme: ${p.name}`);
}

function syncNavUI() {
  document.querySelectorAll("[data-nav]").forEach((btn) => {
    btn.classList.toggle("active", btn.dataset.nav === state.nav);
  });
}

function navigate(target) {
  if (!["home", "movies", "series", "anime", "world", "tv", "shorts", "profile"].includes(target)) target = "home";
  state.nav = target;
  window.location.hash = target;
  syncNavUI();

  if (target === "movies") {
    state.searchQuery = "";
    state.browseCategory = "movies";
    state.browseCountry = "All";
    state.browsePlatform = null;
    loadExploreCatalog(1);
  } else if (target === "series") {
    state.searchQuery = "";
    state.browseCategory = "tv";
    state.browseCountry = "All";
    state.browsePlatform = null;
    loadExploreCatalog(1);
  } else if (target === "anime") {
    state.searchQuery = "";
    state.browseCategory = "anime";
    state.browseCountry = "Japan";
    state.browsePlatform = null;
    loadExploreCatalog(1);
  } else if (target === "world") {
    if (!state.exploreItems.length && !state.searchQuery) loadExploreCatalog(1);
    else render();
  } else if (target === "tv") {
    if (!state.tvChannels.length) loadTv(false);
    else render();
  } else if (target === "shorts") {
    if (!state.reels.length) loadReels(1);
    else render();
  } else {
    render();
  }
  window.scrollTo({ top: 0, behavior: "smooth" });
}

const itemRegistry = new Map();
function registerItems(list = []) {
  for (const it of list) {
    if (it?.id) itemRegistry.set(it.id, it);
  }
}

function posterImgHtml(rawUrl, altText) {
  const proxied = posterUrl(rawUrl);
  const direct = safeHttp(rawUrl);
  if (!proxied && !direct) {
    return `<div class="poster-fallback">${esc(altText)}</div>`;
  }
  return `
    <img src="${esc(proxied || direct)}" data-direct="${direct}" alt="${esc(altText)}" loading="lazy" onerror="window.__cyntriaImgErr(this)" />
    <div class="poster-fallback hidden">${esc(altText)}</div>
  `;
}

function renderPosterCard(item, { rank = null, progress = null } = {}) {
  const pct = progress && progress.durationSeconds > 10
    ? Math.min(100, Math.max(4, Math.round((progress.positionSeconds / progress.durationSeconds) * 100)))
    : 0;

  return `
    <div class="poster-card" data-open-media="${esc(item.id)}">
      <div class="poster-thumb">
        ${posterImgHtml(item.posterUrl || item.backdropUrl, item.title)}
        <div class="poster-hover-overlay">
          <div class="play-circle">${SVG.playBig}</div>
        </div>
        <div class="poster-top-badges">
          ${item.rating ? `<span class="pill-dark">★ ${esc(item.rating)}</span>` : `<span></span>`}
          ${item.qualityBadge ? `<span class="pill-accent">${esc(item.qualityBadge)}</span>` : ""}
        </div>
        ${rank ? `<div class="rank-num">${rank}</div>` : ""}
        ${pct ? `<div class="progress-track"><div class="progress-fill" style="width:${pct}%"></div></div>` : ""}
      </div>
      <div class="poster-title">${esc(item.title)}</div>
      <div class="poster-sub">${esc([item.year, item.country || item.mediaType].filter(Boolean).join(" • "))}</div>
    </div>
  `;
}

function renderCarouselSection(id, title, items, { ranked = false, moreNav = null } = {}) {
  if (!items?.length) return "";
  registerItems(items);
  return `
    <section class="section-block">
      <div class="section-header">
        <h2 class="section-title">${esc(title)}</h2>
        ${moreNav ? `<button class="section-more" data-nav="${esc(moreNav)}">Explore All ${SVG.right}</button>` : ""}
      </div>
      <div class="carousel-shell">
        <button class="row-arrow prev" data-scroll-row="${esc(id)}" data-dir="-1" aria-label="Scroll left">${SVG.left}</button>
        <div class="poster-row" id="row-${esc(id)}">
          ${items.map((it, idx) => renderPosterCard(it, { rank: ranked ? idx + 1 : null })).join("")}
        </div>
        <button class="row-arrow next" data-scroll-row="${esc(id)}" data-dir="1" aria-label="Scroll right">${SVG.right}</button>
      </div>
    </section>
  `;
}

function renderAnnouncement() {
  const a = state.remoteConfig?.announcement;
  if (!a || state.announcementDismissed) return "";
  const title = typeof a === "string" ? "Notice" : (a.title || "Announcement");
  const msg = typeof a === "string" ? a : (a.message || a.body || "");
  if (!msg) return "";
  return `
    <div class="announcement-bar glass">
      <div>
        <div style="font-weight:800; font-size:13.5px; color:var(--accent);">${esc(title)}</div>
        <div style="font-size:13px; color:var(--text-secondary); margin-top:2px;">${esc(msg)}</div>
      </div>
      <button class="icon-btn" id="dismiss-announcement" aria-label="Dismiss">✕</button>
    </div>
  `;
}

function renderHome() {
  if (state.remoteConfig?.maintenanceOn) {
    return `
      <div class="empty-state glass" style="margin-top: 32px;">
        <h2 class="section-title">Maintenance Mode</h2>
        <p>${esc(state.remoteConfig.maintenanceMsg || "Cyntria servers are upgrading. Please check back shortly.")}</p>
      </div>
    `;
  }

  const quickRegions = `
    <div class="chip-row">
      ${WORLD_COUNTRIES.slice(0, 10).map((c) => `
        <button class="chip ${c.id === "All" ? "active" : ""}" data-quick-country="${esc(c.id)}">${esc(c.label)}</button>
      `).join("")}
    </div>
  `;

  if (state.homeLoading && !state.homeFeed) {
    return `
      ${quickRegions}
      <div class="skeleton" style="height: 410px; margin: 12px 0 26px; border-radius: 24px;"></div>
      <div class="poster-row">${Array.from({ length: 8 }, () => `<div class="skeleton" style="width:162px; height:243px; flex:0 0 auto;"></div>`).join("")}</div>
    `;
  }

  const feed = state.homeFeed || { banners: [], sections: [], sportsMatches: [], trendingItems: [], rankingItems: [] };
  registerItems([...feed.banners, ...feed.trendingItems, ...feed.rankingItems]);
  feed.sections.forEach((s) => registerItems(s.items));

  const banners = feed.banners || [];
  const activeHero = banners[state.heroIdx % Math.max(1, banners.length)];
  const heroHtml = activeHero
    ? (() => {
        const bgProxied = posterUrl(activeHero.backdropUrl || activeHero.posterUrl);
        const bgDirect = safeHttp(activeHero.backdropUrl || activeHero.posterUrl);
        const saved = LibraryStore.isInWatchlist(activeHero);
        return `
          <section class="hero-wrap">
            ${(bgProxied || bgDirect) ? `<img class="hero-bg" src="${esc(bgProxied || bgDirect)}" data-direct="${bgDirect}" alt="${esc(activeHero.title)}" onerror="if(this.dataset.direct && !this.dataset.t){this.dataset.t='1';this.src=this.dataset.direct;}" />` : ""}
            <div class="hero-scrim"></div>
            <button class="hero-arrow prev" id="hero-prev" aria-label="Previous">${SVG.left}</button>
            <button class="hero-arrow next" id="hero-next" aria-label="Next">${SVG.right}</button>
            <div class="hero-content">
              <div class="hero-badges">
                <span class="badge-accent">${esc(activeHero.mediaType || "FEATURED")}</span>
                ${activeHero.rating ? `<span class="pill-dark">★ ${esc(activeHero.rating)}</span>` : ""}
                ${activeHero.year ? `<span class="pill-dark">${esc(activeHero.year)}</span>` : ""}
                ${activeHero.country ? `<span class="pill-dark">${esc(activeHero.country)}</span>` : ""}
              </div>
              <h1 class="hero-title">${esc(activeHero.title)}</h1>
              ${activeHero.description ? `<p class="hero-desc">${esc(activeHero.description)}</p>` : ""}
              <div class="hero-actions">
                <button class="btn-primary" data-open-media="${esc(activeHero.id)}">${SVG.play} Watch Now</button>
                <button class="btn-glass" id="hero-watchlist-btn">${saved ? `${SVG.check} In My List` : `${SVG.plus} My List`}</button>
              </div>
            </div>
            <div class="hero-dots">
              ${banners.slice(0, 7).map((_, i) => `<button class="hero-dot ${i === (state.heroIdx % banners.length) ? "active" : ""}" data-hero-dot="${i}" aria-label="Slide ${i + 1}"></button>`).join("")}
            </div>
          </section>
        `;
      })()
    : "";

  const history = LibraryStore.getHistory();
  history.forEach((h) => registerItems([h.item]));
  const historyHtml = history.length
    ? `
      <section class="section-block">
        <div class="section-header"><h2 class="section-title">Continue Watching</h2></div>
        <div class="poster-row">${history.slice(0, 12).map((h) => renderPosterCard(h.item, { progress: h })).join("")}</div>
      </section>
    `
    : "";

  const sportsHtml = feed.sportsMatches?.length
    ? `
      <section class="section-block">
        <div class="section-header"><h2 class="section-title">Live Sports</h2></div>
        <div class="poster-row">
          ${feed.sportsMatches.map((m, idx) => `
            <div class="sports-card glass" data-open-sports="${idx}">
              <div style="display:flex; justify-content:space-between; align-items:center; font-size:11px; color:var(--text-secondary);">
                <span>${esc(m.league)}</span>
                <span class="badge-accent" style="${m.isLive ? "background:#ef4444;" : ""}">${esc(m.statusText)}</span>
              </div>
              <div class="sports-teams">
                <span>${esc(m.homeTeam)}</span>
                <span style="color:var(--accent);">${esc(m.scoreText)}</span>
                <span>${esc(m.awayTeam)}</span>
              </div>
            </div>
          `).join("")}
        </div>
      </section>
    `
    : "";

  const top10 = (feed.rankingItems?.length ? feed.rankingItems : feed.trendingItems || []).slice(0, 10);
  const top10Html = renderCarouselSection("top10", "Top 10 Trending Worldwide", top10, { ranked: true, moreNav: "world" });
  const upcomingHtml = renderCarouselSection("upcoming", "Coming Soon", (feed.upcomingItems || []).slice(0, 16));
  const sectionsHtml = (feed.sections || [])
    .map((sec, idx) => renderCarouselSection(`sec_${idx}`, sec.title, sec.items))
    .join("");

  return `${renderAnnouncement()}${quickRegions}${heroHtml}${historyHtml}${top10Html}${sportsHtml}${sectionsHtml}${upcomingHtml}`;
}

function renderWorldOrCategory() {
  registerItems(state.exploreItems);
  const recent = LibraryStore.getSearchHistory();
  const hot = state.exploreMeta.hotSearches || [];
  const genres = ["All", ...(state.exploreMeta.genres || [])];
  const years = ["All", ...(state.exploreMeta.years || [])];

  const heading = state.searchQuery
    ? `Search: "${state.searchQuery}"`
    : state.browsePlatform
      ? `${state.browsePlatform} Originals`
      : state.nav === "movies"
        ? "Movies Worldwide"
        : state.nav === "series"
          ? "TV Series & Dramas"
          : state.nav === "anime"
            ? "Anime Collection"
            : state.browseCountry !== "All"
              ? `${WORLD_COUNTRIES.find((c) => c.id === state.browseCountry)?.label || state.browseCountry} Cinema`
              : "World Cinema Explorer";

  return `
    <section class="section-block" style="padding-top: 14px;">
      <div class="section-header" style="margin-bottom: 10px;">
        <h1 class="section-title" style="font-size: 24px;">${esc(heading)}</h1>
        ${state.searchQuery || state.browsePlatform || state.browseCountry !== "All"
          ? `<button id="reset-filters-btn" class="chip">Reset Filters</button>`
          : ""}
      </div>

      ${recent.length && !state.searchQuery
        ? `<div class="control-row" style="margin-bottom: 10px;">
             <span style="font-size:11px; color:var(--text-muted); font-weight:700;">RECENT:</span>
             ${recent.slice(0, 6).map((r) => `<button class="chip" data-pick-query="${esc(r)}">${esc(r)}</button>`).join("")}
           </div>`
        : ""}

      ${hot.length && !state.searchQuery
        ? `<div class="chip-row" style="padding-top: 2px;">
             ${hot.slice(0, 12).map((h) => `<button class="chip" data-pick-query="${esc(h)}">${esc(h)}</button>`).join("")}
           </div>`
        : ""}

      <div style="margin-top:8px;">
        <div style="font-size:11px; color:var(--text-muted); font-weight:800; letter-spacing:0.05em; margin-bottom:4px;">WORLD REGIONS</div>
        <div class="chip-row" style="padding-top:2px;">
          ${WORLD_COUNTRIES.map((c) => `<button class="chip ${!state.browsePlatform && state.browseCountry === c.id ? "active" : ""}" data-country="${esc(c.id)}">${esc(c.label)}</button>`).join("")}
        </div>
      </div>

      <div style="margin-top:4px;">
        <div style="font-size:11px; color:var(--text-muted); font-weight:800; letter-spacing:0.05em; margin-bottom:4px;">OTT PLATFORMS</div>
        <div class="chip-row" style="padding-top:2px;">
          <button class="chip ${!state.browsePlatform ? "active" : ""}" data-platform="">All</button>
          ${OTT_PLATFORMS.map((p) => `<button class="chip ${state.browsePlatform === p ? "active" : ""}" data-platform="${esc(p)}">${esc(p)}</button>`).join("")}
        </div>
      </div>

      <div class="control-row" style="margin-top:10px;">
        <select id="browse-cat" class="select-pill">
          <option value="movies" ${state.browseCategory === "movies" ? "selected" : ""}>Movies</option>
          <option value="tv" ${state.browseCategory === "tv" ? "selected" : ""}>Series / TV</option>
          <option value="anime" ${state.browseCategory === "anime" ? "selected" : ""}>Anime</option>
        </select>
        <select id="browse-genre" class="select-pill">
          ${genres.map((g) => `<option value="${esc(g)}" ${state.browseGenre === g ? "selected" : ""}>Genre: ${esc(g)}</option>`).join("")}
        </select>
        <select id="browse-year" class="select-pill">
          ${years.map((y) => `<option value="${esc(y)}" ${state.browseYear === y ? "selected" : ""}>Year: ${esc(y)}</option>`).join("")}
        </select>
      </div>
    </section>

    <section class="section-block">
      ${state.exploreLoading && !state.exploreItems.length
        ? `<div class="poster-grid">${Array.from({ length: 14 }, () => `<div class="skeleton" style="aspect-ratio:2/3;"></div>`).join("")}</div>`
        : state.exploreItems.length
          ? `<div class="poster-grid">${state.exploreItems.map((it) => renderPosterCard(it)).join("")}</div>
             <div style="text-align:center; margin-top:24px;">
               <button class="btn-primary" id="explore-load-more">${state.exploreLoading ? "Loading..." : "Load More Titles"}</button>
             </div>`
          : `<div class="empty-state">No titles matched these filters. Try resetting filters or searching by title.</div>`}
    </section>
  `;
}

function renderTv() {
  const q = state.tvQuery.trim().toLowerCase();
  const filtered = state.tvChannels.filter((ch) => {
    const groupOk = state.tvGroup === "All" || ch.group === state.tvGroup || ch.tags.includes(state.tvGroup);
    const queryOk = !q || ch.name.toLowerCase().includes(q) || ch.group.toLowerCase().includes(q);
    return groupOk && queryOk;
  });

  return `
    <section class="section-block" style="padding-top: 14px;">
      <div class="search-bar">
        <div class="search-input-wrap glass">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2"><circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/></svg>
          <input id="tv-search-input" type="search" value="${esc(state.tvQuery)}" placeholder="Search Live TV channels (Somoy, Jamuna, T Sports, Zee...)" />
        </div>
        <button id="tv-refresh-btn" class="select-pill">Refresh</button>
      </div>

      <div class="chip-row">
        ${TV_GROUPS.map((g) => `<button class="chip ${state.tvGroup === g ? "active" : ""}" data-tv-group="${esc(g)}">${esc(g)}</button>`).join("")}
      </div>

      ${state.tvLoading && !state.tvChannels.length
        ? `<div class="tv-grid">${Array.from({ length: 12 }, () => `<div class="skeleton" style="height:142px;"></div>`).join("")}</div>`
        : filtered.length
          ? `<div class="tv-grid">
              ${filtered.map((ch) => {
                const logo = safeHttp(ch.logo);
                return `
                  <div class="tv-card glass" data-open-tv="${esc(ch.id)}">
                    <div class="tv-logo-box">
                      <span class="live-tag">LIVE</span>
                      ${logo
                        ? `<img src="${logo}" alt="${esc(ch.name)}" loading="lazy" referrerpolicy="no-referrer" />`
                        : `<span style="font-family:var(--font-display); font-weight:800; color:var(--accent);">${esc(ch.name.slice(0, 3).toUpperCase())}</span>`}
                    </div>
                    <div>
                      <div style="font-weight:800; font-size:13.5px; white-space:nowrap; overflow:hidden; text-overflow:ellipsis;">${esc(ch.name)}</div>
                      <div style="font-size:11px; color:var(--text-secondary); margin-top:2px;">${esc(ch.group)} • ${ch.sources.length} feed${ch.sources.length > 1 ? "s" : ""}</div>
                    </div>
                  </div>
                `;
              }).join("")}
            </div>`
          : `<div class="empty-state">No Live TV channels matched "${esc(state.tvQuery)}".</div>`}
    </section>
  `;
}

function renderShorts() {
  if (state.reelsLoading && !state.reels.length) {
    return `<div class="skeleton" style="height: calc(100vh - 150px); margin-top: 12px; border-radius: 20px;"></div>`;
  }
  if (!state.reels.length) {
    return `
      <div class="empty-state" style="margin-top: 20px;">
        <p>Could not load trailers right now.</p>
        <button class="btn-primary" id="reels-retry-btn">Retry Shorts</button>
      </div>
    `;
  }
  state.reels.forEach((r) => registerItems([{ id: r.subjectId || r.id, title: r.title, posterUrl: r.posterUrl, backdropUrl: r.posterUrl, detailPath: r.detailPath, source: "moviebox", mediaType: "MOVIE", description: r.description }]));

  return `
    <div style="padding-top:10px;">
      <div class="reels-viewport" id="reels-viewport">
        ${state.reels.map((r, i) => `
          <div class="reel-slide" data-reel-idx="${i}">
            <video playsinline loop ${state.reelsMuted ? "muted" : ""} preload="metadata" poster="${esc(posterUrl(r.posterUrl))}" data-reel-src="${esc(proxiedUrl(r.videoUrl, { Referer: "https://movie-box.co/" }))}" data-direct-src="${safeHttp(r.videoUrl)}"></video>
            <div class="reel-overlay">
              <div style="max-width:72%;">
                <span class="badge-accent">${esc(r.category)}</span>
                <h2 style="margin:8px 0 4px; font-family:var(--font-display); font-size:22px; color:#fff;">${esc(r.title)}</h2>
                <p style="margin:0 0 12px; font-size:13px; color:rgba(255,255,255,0.82); display:-webkit-box; -webkit-line-clamp:2; -webkit-box-orient:vertical; overflow:hidden;">${esc(r.description)}</p>
                <button class="btn-primary" data-open-reel="${i}">${SVG.play} Watch Full Title</button>
              </div>
              <div style="display:flex; flex-direction:column; gap:10px;">
                <button class="icon-btn" data-reel-mute style="background:rgba(0,0,0,0.6); color:#fff;">${state.reelsMuted ? SVG.volOff : SVG.volOn}</button>
              </div>
            </div>
          </div>
        `).join("")}
      </div>
    </div>
  `;
}

function renderProfile() {
  const watchlist = LibraryStore.getWatchlist();
  const history = LibraryStore.getHistory();
  const reminders = LibraryStore.getReminders();
  registerItems(watchlist);
  registerItems(history.map((h) => h.item));
  registerItems(reminders);

  const hasPin = Boolean(localStorage.getItem("cyntria_vault_pin"));

  let listHtml = "";
  if (state.profileSegment === "watchlist") {
    listHtml = watchlist.length
      ? `<div class="poster-grid">${watchlist.map((it) => renderPosterCard(it)).join("")}</div>`
      : `<div class="empty-state">Your Watchlist is empty. Click "+ My List" on any title.</div>`;
  } else if (state.profileSegment === "history") {
    listHtml = history.length
      ? `<div style="display:flex; justify-content:flex-end; margin-bottom:10px;"><button id="clear-history-btn" class="chip">Clear History</button></div>
         <div class="poster-grid">${history.map((h) => renderPosterCard(h.item, { progress: h })).join("")}</div>`
      : `<div class="empty-state">No watch history yet.</div>`;
  } else {
    listHtml = reminders.length
      ? `<div class="poster-grid">${reminders.map((it) => renderPosterCard(it)).join("")}</div>`
      : `<div class="empty-state">No upcoming release reminders saved.</div>`;
  }

  return `
    <section class="section-block" style="padding-top:14px;">
      <div class="control-row" style="justify-content:space-between; margin-bottom:14px;">
        <div class="control-row">
          <button class="chip ${state.profileSegment === "watchlist" ? "active" : ""}" data-prof-seg="watchlist">My List (${watchlist.length})</button>
          <button class="chip ${state.profileSegment === "history" ? "active" : ""}" data-prof-seg="history">History (${history.length})</button>
          <button class="chip ${state.profileSegment === "reminders" ? "active" : ""}" data-prof-seg="reminders">Reminders (${reminders.length})</button>
        </div>
        ${state.installPrompt ? `<button id="pwa-install-btn" class="btn-primary" style="padding:8px 16px; font-size:13px;">Install App</button>` : ""}
      </div>
      ${listHtml}
    </section>

    <section class="section-block card-box glass">
      <h2 class="section-title" style="margin-bottom:12px;">Theme &amp; Appearance</h2>
      <div class="theme-grid">
        ${CYNTRIA_PALETTES.map((p, i) => `
          <button class="theme-swatch ${state.themeIdx === i ? "active" : ""}" style="${state.themeIdx === i ? "border-color:var(--accent);" : ""}" data-pick-theme="${i}">
            <span class="swatch-dot" style="background:linear-gradient(135deg, ${p.accent}, ${p.accentDark});"></span>
            <span style="font-size:12px; font-weight:700;">${esc(p.name)}</span>
          </button>
        `).join("")}
      </div>
    </section>

    <section class="section-block card-box glass">
      <h2 class="section-title" style="margin-bottom:8px;">Preferences &amp; MovieBox Engine</h2>

      <div class="setting-row">
        <div>
          <div style="font-weight:700; font-size:14px;">Catalog Language</div>
          <div style="font-size:12px; color:var(--text-secondary);">Preferred language for MovieBox titles</div>
        </div>
        <select id="profile-lang-select" class="select-pill">
          ${LANGUAGES.map((l) => `<option value="${l.code}" ${state.lang === l.code ? "selected" : ""}>${esc(l.label)}</option>`).join("")}
        </select>
      </div>

      <div class="setting-row">
        <div>
          <div style="font-weight:700; font-size:14px;">Family Safe Mode</div>
          <div style="font-size:12px; color:var(--text-secondary);">Hide mature titles from home &amp; search</div>
        </div>
        <button id="toggle-safe-mode" class="chip ${state.safeMode ? "active" : ""}">${state.safeMode ? "ON" : "OFF"}</button>
      </div>

      <div class="setting-row">
        <div>
          <div style="font-weight:700; font-size:14px;">18+ PIN Vault</div>
          <div style="font-size:12px; color:var(--text-secondary);">${hasPin ? (state.vaultUnlocked ? "Unlocked for this session" : "PIN protected") : "Set a PIN to unlock mature search"}</div>
        </div>
        <button id="open-vault-btn" class="select-pill">${hasPin ? (state.vaultUnlocked ? "Lock Vault" : "Unlock 18+") : "Create PIN"}</button>
      </div>

      <div class="setting-row" style="flex-direction:column; align-items:stretch;">
        <div style="display:flex; justify-content:space-between; align-items:center;">
          <div>
            <div style="font-weight:700; font-size:14px;">MovieBox Edge Connection</div>
            <div style="font-size:12px; color:var(--text-secondary);">Auto-uses built-in anti-block proxy; set custom proxy only for static hosts</div>
          </div>
          <button id="ping-server-btn" class="select-pill">Ping MovieBox</button>
        </div>
        <div style="display:flex; gap:8px; margin-top:6px;">
          <input id="custom-proxy-input" class="input-field" value="${esc(getProxyBase())}" placeholder="https://your-cyntria-site.workers.dev (optional)" />
          <button id="save-proxy-btn" class="btn-primary" style="padding:8px 16px; font-size:13px;">Save</button>
        </div>
        ${state.pingResult ? `<div style="font-size:12px; color:var(--accent); font-weight:700; margin-top:4px;">Status: ${state.pingResult.online ? `Online (${state.pingResult.latencyMs}ms)` : "Offline / Blocked"}</div>` : ""}
      </div>
    </section>
  `;
}

function render() {
  const view = $("app-view");
  if (!view) return;
  if (state.reelsObserver) {
    state.reelsObserver.disconnect();
    state.reelsObserver = null;
  }

  let html = "";
  if (state.nav === "home") html = renderHome();
  else if (["movies", "series", "anime", "world"].includes(state.nav)) html = renderWorldOrCategory();
  else if (state.nav === "tv") html = renderTv();
  else if (state.nav === "shorts") html = renderShorts();
  else if (state.nav === "profile") html = renderProfile();

  view.innerHTML = html;
  if (state.nav === "shorts") setupReelsObserver();
}

function setupReelsObserver() {
  const vp = $("reels-viewport");
  if (!vp) return;
  const slides = Array.from(vp.querySelectorAll(".reel-slide"));
  state.reelsObserver = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        const video = entry.target.querySelector("video");
        if (!video) continue;
        if (entry.isIntersecting && entry.intersectionRatio >= 0.65) {
          if (!video.src) {
            video.src = video.dataset.reelSrc;
            video.onerror = () => {
              if (video.dataset.directSrc && video.src !== video.dataset.directSrc) {
                video.src = video.dataset.directSrc;
                video.play().catch(() => {});
              }
            };
          }
          video.muted = state.reelsMuted;
          video.play().catch(() => {});
          const idx = Number(entry.target.dataset.reelIdx);
          if (idx >= state.reels.length - 2 && !state.reelsLoading) {
            loadReels(state.reelsPage + 1);
          }
        } else {
          video.pause();
        }
      }
    },
    { root: vp, threshold: 0.65 }
  );
  slides.forEach((s) => state.reelsObserver.observe(s));
}

// ---------- Data Loaders ----------
async function loadHome() {
  // Instant render from disk snapshot if available
  const snap = CyntriaApi.getCachedHomeSnapshot(state.lang, state.safeMode);
  if (snap && !state.homeFeed) {
    state.homeFeed = snap;
    state.homeLoading = false;
    render();
    startHeroRotation();
  } else {
    state.homeLoading = !state.homeFeed;
    render();
  }

  try {
    const fresh = await CyntriaApi.getHome({ lang: state.lang, safeMode: state.safeMode });
    if (fresh?.banners?.length || fresh?.sections?.length) {
      state.homeFeed = fresh;
    }
  } catch {}
  state.homeLoading = false;
  if (state.nav === "home") render();
  startHeroRotation();
}

function startHeroRotation() {
  clearInterval(state.heroTimer);
  state.heroTimer = setInterval(() => {
    const len = state.homeFeed?.banners?.length || 0;
    if (state.nav === "home" && len > 1 && !state.modal) {
      state.heroIdx = (state.heroIdx + 1) % Math.min(7, len);
      render();
    }
  }, 6500);
}

async function loadExploreCatalog(page = 1) {
  if (state.exploreLoading && page > 1) return;
  state.exploreLoading = true;
  if (page === 1) state.exploreItems = [];
  render();

  const items = state.searchQuery
    ? await CyntriaApi.search(state.searchQuery, { page, lang: state.lang, safeMode: state.safeMode })
    : await CyntriaApi.browseCatalog({
        category: state.browseCategory,
        genre: state.browseGenre,
        year: state.browseYear,
        country: state.browseCountry,
        platform: state.browsePlatform,
        page,
        lang: state.lang,
        safeMode: state.safeMode
      });

  if (page === 1) {
    state.exploreItems = items;
  } else {
    const seen = new Set(state.exploreItems.map((i) => i.id));
    state.exploreItems.push(...items.filter((i) => !seen.has(i.id)));
  }
  state.explorePage = page;
  state.exploreLoading = false;
  render();
}

async function loadTv(force = false) {
  state.tvLoading = true;
  render();
  const extra = state.remoteConfig?.extraTvUrl || "";
  const list = await loadTvChannels(force, extra);
  state.tvChannels = list;
  state.tvLoading = false;
  render();
  if (list.length) {
    state.tvChannels = await attachTvLogos(list);
    if (state.nav === "tv") render();
  }
}

async function loadReels(page = 1) {
  if (state.reelsLoading) return;
  state.reelsLoading = true;
  if (page === 1) render();
  const more = await CyntriaApi.getReels(page, { lang: state.lang, safeMode: state.safeMode });
  if (page === 1) state.reels = more;
  else {
    const seen = new Set(state.reels.map((r) => r.videoUrl));
    state.reels.push(...more.filter((r) => !seen.has(r.videoUrl)));
  }
  state.reelsPage = page;
  state.reelsLoading = false;
  if (state.nav === "shorts") render();
}

// ---------- Player & Detail Modal ----------
function updateModalStatus(msg, retryBtn = false) {
  const st = $("player-status");
  if (!st) return;
  if (!msg) {
    st.classList.add("hidden");
    st.innerHTML = "";
    return;
  }
  st.classList.remove("hidden");
  st.innerHTML = `
    ${retryBtn ? "" : `<div class="spinner"></div>`}
    <div style="font-size:13.5px; font-weight:700; color:#fff;">${esc(msg)}</div>
    ${retryBtn ? `<button id="retry-stream-btn" class="btn-primary" style="padding:8px 18px; font-size:13px;">Try Next Quality</button>` : ""}
  `;
}

function playCurrentStream() {
  const m = state.modal;
  if (!m) return;
  const video = $("player-video");
  const subEl = $("subtitle-overlay");
  const stream = m.streams[m.streamIdx];
  if (!stream) {
    updateModalStatus("No playable stream found for this title.", m.streams.length > 0);
    return;
  }

  updateModalStatus(`Connecting ${stream.label}...`);
  let startSec = 0;
  if (m.kind === "media") {
    const hist = LibraryStore.getHistory().find((h) => h.id === m.item.id && h.season === m.season && h.episode === m.episode);
    if (hist && hist.positionSeconds > 10) startSec = hist.positionSeconds;
  }

  let lastSaved = 0;
  attachStreamToVideo({
    videoEl: video,
    subtitleEl: subEl,
    stream,
    startSeconds: startSec,
    useProxy: true,
    onReady: () => {
      updateModalStatus("");
      m.isPlaying = true;
      updateMiniPlayer();
    },
    onProgress: (t, d) => {
      if (m.kind === "media" && Math.abs(t - lastSaved) >= 4) {
        lastSaved = t;
        LibraryStore.updateHistory(m.item, m.season, m.episode, t, d);
      }
    },
    onError: (failedUrl) => {
      m.failedUrls.add(failedUrl);
      const nextIdx = m.streams.findIndex((s) => !m.failedUrls.has(s.url));
      if (nextIdx >= 0) {
        m.streamIdx = nextIdx;
        renderDetailBody();
        playCurrentStream();
      } else {
        updateModalStatus("Stream unavailable right now. Try another quality or episode.", true);
      }
    }
  });
}

function renderDetailBody() {
  const m = state.modal;
  const body = $("detail-body");
  if (!m || !body) return;

  if (m.kind === "tv") {
    const ch = m.channel;
    body.innerHTML = `
      <div>
        <span class="badge-accent" style="background:#ef4444;">LIVE TV</span>
        <h2 style="font-family:var(--font-display); font-size:24px; margin:8px 0 4px;">${esc(ch.name)}</h2>
        <div style="font-size:13px; color:var(--text-secondary);">${esc(ch.group)} • ${m.streams.length} live feeds</div>
      </div>
      <div>
        <div style="font-size:12px; font-weight:700; color:var(--text-muted); margin-bottom:8px;">SWITCH LIVE FEED</div>
        <div class="control-row">
          ${m.streams.map((s, i) => `<button class="chip ${i === m.streamIdx ? "active" : ""}" data-pick-stream="${i}">${esc(s.label)}</button>`).join("")}
        </div>
      </div>
    `;
    return;
  }

  if (m.kind === "sports") {
    const sp = m.match;
    body.innerHTML = `
      <div>
        <span class="badge-accent" style="background:#ef4444;">LIVE SPORTS</span>
        <h2 style="font-family:var(--font-display); font-size:24px; margin:8px 0 4px;">${esc(sp.homeTeam)} vs ${esc(sp.awayTeam)}</h2>
        <div style="font-size:13.5px; color:var(--text-secondary);">${esc(sp.league)} • ${esc(sp.scoreText)} • ${esc(sp.statusText)}</div>
      </div>
    `;
    return;
  }

  const d = m.detail || { item: m.item, synopsis: "", seasons: [], cast: [], dubVersions: [], related: [] };
  const item = d.item || m.item;
  registerItems(d.related || []);
  const inWatchlist = LibraryStore.isInWatchlist(item);
  const reminded = LibraryStore.isReminded(item);
  const currentStream = m.streams[m.streamIdx];
  const dlHref = currentStream && currentStream.format !== "HLS"
    ? safeHttp(proxiedUrl(currentStream.url, currentStream.headers || {}, `${item.title.replace(/[^a-z0-9]+/gi, "_")}.mp4`))
    : "";

  const activeSeason = d.seasons.find((s) => s.seasonNumber === m.season) || d.seasons[0];

  body.innerHTML = `
    <div style="display:flex; flex-wrap:wrap; justify-content:space-between; gap:12px; align-items:flex-start;">
      <div style="flex:1; min-width:240px;">
        <div class="control-row" style="margin-bottom:8px;">
          <span class="badge-accent">${esc(item.mediaType || "MOVIE")}</span>
          ${item.year ? `<span class="pill-dark">${esc(item.year)}</span>` : ""}
          ${item.rating ? `<span class="pill-dark">★ ${esc(item.rating)}</span>` : ""}
          ${d.durationText ? `<span class="pill-dark">${esc(d.durationText)}</span>` : ""}
          ${item.country ? `<span class="pill-dark">${esc(item.country)}</span>` : ""}
        </div>
        <h2 style="font-family:var(--font-display); font-size:clamp(22px,3vw,30px); margin:0 0 6px;">${esc(item.title)}</h2>
        ${item.genres?.length ? `<div style="font-size:12.5px; color:var(--text-secondary);">${esc(item.genres.join(" • "))}</div>` : ""}
      </div>
      <div class="control-row">
        <button id="modal-watchlist-btn" class="chip ${inWatchlist ? "active" : ""}">${inWatchlist ? `${SVG.check} In My List` : `${SVG.plus} My List`}</button>
        <button id="modal-remind-btn" class="chip ${reminded ? "active" : ""}">${reminded ? "Reminded" : "Remind Me"}</button>
        ${dlHref ? `<a href="${dlHref}" download class="btn-primary" style="text-decoration:none; padding:8px 16px; font-size:13px;">${SVG.dl} Download MP4</a>` : ""}
      </div>
    </div>

    ${d.synopsis ? `<p style="margin:0; font-size:14px; line-height:1.55; color:var(--text-secondary);">${esc(d.synopsis)}</p>` : ""}

    <div>
      <div style="font-size:12px; font-weight:700; color:var(--text-muted); margin-bottom:8px;">QUALITY ${m.loadingStreams ? "(Loading...)" : ""}</div>
      <div class="control-row">
        ${m.streams.length
          ? m.streams.map((s, i) => `<button class="chip ${i === m.streamIdx ? "active" : ""}" data-pick-stream="${i}">${esc(s.label)}</button>`).join("")
          : `<span style="font-size:13px; color:var(--text-secondary);">${m.loadingStreams ? "Fetching MovieBox streams..." : "No stream links returned."}</span>`}
      </div>
    </div>

    ${m.captions.length
      ? `<div>
           <div style="font-size:12px; font-weight:700; color:var(--text-muted); margin-bottom:8px;">SUBTITLES</div>
           <div class="control-row">
             <button class="chip ${m.captionIdx < 0 ? "active" : ""}" data-pick-sub="-1">Off</button>
             ${m.captions.map((c, i) => `<button class="chip ${i === m.captionIdx ? "active" : ""}" data-pick-sub="${i}">${esc(c.label)}</button>`).join("")}
           </div>
         </div>`
      : ""}

    ${d.dubVersions?.length
      ? `<div>
           <div style="font-size:12px; font-weight:700; color:var(--text-muted); margin-bottom:8px;">AUDIO DUBS</div>
           <div class="control-row">
             ${d.dubVersions.map((dv, i) => `<button class="chip ${dv.subjectId === item.id ? "active" : ""}" data-pick-dub="${i}">${esc(dv.label)}</button>`).join("")}
           </div>
         </div>`
      : ""}

    ${d.seasons?.length
      ? `<div>
           <div class="control-row" style="margin-bottom:10px;">
             <span style="font-size:12px; font-weight:700; color:var(--text-muted);">SEASONS</span>
             ${d.seasons.map((s) => `<button class="chip ${s.seasonNumber === m.season ? "active" : ""}" data-pick-season="${s.seasonNumber}">S${s.seasonNumber}</button>`).join("")}
           </div>
           <div class="ep-grid">
             ${(activeSeason?.episodes || []).map((ep) => `
               <button class="ep-btn ${ep.episode === m.episode && ep.season === m.season ? "active" : ""}" data-pick-ep="${ep.episode}" data-ep-se="${ep.season}">
                 <div style="font-size:12px; font-weight:800;">E${ep.episode}</div>
                 <div style="font-size:11px; opacity:0.85; white-space:nowrap; overflow:hidden; text-overflow:ellipsis;">${esc(ep.title)}</div>
               </button>
             `).join("")}
           </div>
         </div>`
      : ""}

    ${d.cast?.length
      ? `<div>
           <div style="font-size:12px; font-weight:700; color:var(--text-muted); margin-bottom:10px;">CAST &amp; CREW</div>
           <div class="cast-row">
             ${d.cast.map((c, i) => `
               <div class="cast-card" data-open-staff="${i}">
                 ${c.avatarUrl ? `<img src="${esc(posterUrl(c.avatarUrl))}" alt="${esc(c.name)}" loading="lazy" />` : `<div style="width:62px;height:62px;border-radius:99px;background:var(--surface-variant);margin:0 auto;display:flex;align-items:center;justify-content:center;font-weight:800;">${esc(c.name.slice(0, 2))}</div>`}
                 <div style="font-size:11.5px; font-weight:700; margin-top:5px;">${esc(c.name)}</div>
                 <div style="font-size:10px; color:var(--text-muted);">${esc(c.role)}</div>
               </div>
             `).join("")}
           </div>
         </div>`
      : ""}

    ${d.related?.length
      ? `<div>
           <div style="font-size:12px; font-weight:700; color:var(--text-muted); margin-bottom:10px;">MORE LIKE THIS</div>
           <div class="poster-row">${d.related.map((it) => renderPosterCard(it)).join("")}</div>
         </div>`
      : ""}
  `;
}

async function openMediaModal(item) {
  $("detail-modal").classList.remove("hidden");
  document.body.style.overflow = "hidden";
  const hist = LibraryStore.getHistory().find((h) => h.id === item.id);
  const isLikelySeries = ["SERIES", "ANIME", "DRAMA"].includes(item.mediaType);
  const initSe = hist?.season ?? (isLikelySeries ? 1 : 0);
  const initEp = hist?.episode ?? (isLikelySeries ? 1 : 0);

  state.modal = {
    kind: "media",
    item,
    detail: null,
    season: initSe,
    episode: initEp,
    streams: [],
    captions: [],
    streamIdx: 0,
    captionIdx: -1,
    failedUrls: new Set(),
    loadingStreams: true,
    minimized: false,
    isPlaying: false
  };
  updateMiniPlayer();
  updateModalStatus("Loading stream...");
  renderDetailBody();

  // Fetch Detail + Streams in parallel so movies start playing almost instantly
  const detailPromise = CyntriaApi.getDetail(item, { lang: state.lang, safeMode: state.safeMode });
  const initialStreamsPromise = CyntriaApi.getStreams(item, initSe, initEp, { lang: state.lang });

  const [detail, initialStreams] = await Promise.all([detailPromise, initialStreamsPromise]);
  if (!state.modal || state.modal.item.id !== item.id) return;

  state.modal.detail = detail;
  if (detail.seasons.length && (state.modal.season === 0 || state.modal.episode === 0)) {
    state.modal.season = detail.seasons[0].seasonNumber;
    state.modal.episode = detail.seasons[0].episodes?.[0]?.episode || 1;
    await resolveAndPlayEpisode();
    return;
  }

  state.modal.streams = initialStreams.streams;
  state.modal.captions = initialStreams.captions;
  state.modal.loadingStreams = false;
  renderDetailBody();
  playCurrentStream();
}

async function resolveAndPlayEpisode() {
  const m = state.modal;
  if (!m || !m.detail) return;
  m.loadingStreams = true;
  m.failedUrls = new Set();
  m.streamIdx = 0;
  m.captionIdx = -1;
  renderDetailBody();
  updateModalStatus("Loading episode stream...");

  const { streams, captions } = await CyntriaApi.getStreams(m.detail.item || m.item, m.season, m.episode, { lang: state.lang });
  if (!state.modal || state.modal.item.id !== m.item.id) return;
  m.streams = streams;
  m.captions = captions;
  m.loadingStreams = false;
  renderDetailBody();
  playCurrentStream();
}

function openTvModal(channelId) {
  const ch = state.tvChannels.find((c) => c.id === channelId);
  if (!ch) return;
  $("detail-modal").classList.remove("hidden");
  document.body.style.overflow = "hidden";
  state.modal = {
    kind: "tv",
    channel: ch,
    streams: ch.sources.map((s, i) => ({
      id: `tv_${i}`,
      label: `Feed ${i + 1} (${s.quality || "Live"})`,
      url: s.url,
      format: s.url.includes(".m3u8") ? "HLS" : "MP4",
      headers: s.headers || {}
    })),
    captions: [],
    streamIdx: 0,
    captionIdx: -1,
    failedUrls: new Set(),
    minimized: false,
    isPlaying: false
  };
  updateMiniPlayer();
  renderDetailBody();
  playCurrentStream();
}

function openSportsModal(matchIdx) {
  const m = state.homeFeed?.sportsMatches?.[matchIdx];
  if (!m) return;
  if (!m.streamUrl) {
    showToast("Stream link not posted yet — check Live TV tab.");
    return;
  }
  $("detail-modal").classList.remove("hidden");
  document.body.style.overflow = "hidden";
  state.modal = {
    kind: "sports",
    match: m,
    streams: [{ id: "sp_0", label: "Live Match Feed", url: m.streamUrl, format: m.streamUrl.includes(".m3u8") ? "HLS" : "MP4", headers: {} }],
    captions: [],
    streamIdx: 0,
    captionIdx: -1,
    failedUrls: new Set(),
    minimized: false,
    isPlaying: false
  };
  updateMiniPlayer();
  renderDetailBody();
  playCurrentStream();
}

function closeModal(stopPlayback = true) {
  $("detail-modal").classList.add("hidden");
  document.body.style.overflow = "";
  if (stopPlayback) {
    destroyPlayer($("player-video"));
    loadSubtitlesIntoOverlay("", $("subtitle-overlay"));
    state.modal = null;
    updateMiniPlayer();
  }
}

function minimizeModal() {
  if (!state.modal) return;
  state.modal.minimized = true;
  $("detail-modal").classList.add("hidden");
  document.body.style.overflow = "";
  updateMiniPlayer();
}

function restoreModal() {
  if (!state.modal) return;
  state.modal.minimized = false;
  $("detail-modal").classList.remove("hidden");
  document.body.style.overflow = "hidden";
  updateMiniPlayer();
}

function updateMiniPlayer() {
  const bar = $("mini-player");
  if (!bar) return;
  const m = state.modal;
  if (!m || !m.minimized) {
    bar.classList.add("hidden");
    return;
  }
  bar.classList.remove("hidden");
  const title = m.kind === "tv" ? m.channel.name : m.kind === "sports" ? `${m.match.homeTeam} vs ${m.match.awayTeam}` : m.item.title;
  const poster = m.kind === "tv" ? m.channel.logo : m.kind === "media" ? posterUrl(m.item.backdropUrl || m.item.posterUrl) : "";
  $("mini-title").textContent = title;
  $("mini-sub").textContent = m.kind === "media" && m.episode > 0 ? `S${m.season} • E${m.episode}` : "Now Playing • Tap to expand";
  $("mini-poster").src = safeHttp(poster) || "/assets/cyntria-logo.svg";
  const video = $("player-video");
  $("mini-toggle-btn").innerHTML = video?.paused ? SVG.play : SVG.pause;
}

async function openStaffModal(member) {
  $("staff-modal").classList.remove("hidden");
  $("staff-modal-title").textContent = member.name;
  $("staff-modal-body").innerHTML = `<div style="padding:20px;text-align:center;"><div class="spinner" style="margin:0 auto;"></div></div>`;
  const data = await CyntriaApi.getStaffDetail(member, { safeMode: state.safeMode });
  registerItems(data.works || []);
  $("staff-modal-body").innerHTML = `
    ${data.bio ? `<p style="font-size:13.5px; line-height:1.5; color:var(--text-secondary); margin-top:0;">${esc(data.bio)}</p>` : ""}
    <div style="font-size:12px; font-weight:700; color:var(--text-muted); margin-bottom:10px;">KNOWN FOR</div>
    ${data.works.length ? `<div class="poster-grid">${data.works.map((w) => renderPosterCard(w)).join("")}</div>` : `<div class="empty-state">No titles found.</div>`}
  `;
}

// ---------- PIN Vault ----------
function openVaultFlow() {
  const savedPin = localStorage.getItem("cyntria_vault_pin");
  if (savedPin && state.vaultUnlocked) {
    state.vaultUnlocked = false;
    state.safeMode = true;
    localStorage.setItem("cyntria_safe_mode", "true");
    showToast("18+ Vault Locked");
    render();
    return;
  }
  $("pin-modal").classList.remove("hidden");
  $("pin-input").value = "";
  $("pin-modal-title").textContent = savedPin ? "Unlock 18+ Vault" : "Create 4-6 Digit Vault PIN";
  $("pin-modal-desc").textContent = savedPin
    ? "Enter your PIN to disable Safe Mode filter for this session."
    : "Choose a 4-6 digit PIN to lock mature search access on this browser.";
  $("pin-input").focus();
}

function submitPin() {
  const pin = ($("pin-input").value || "").trim();
  if (!/^\d{4,6}$/.test(pin)) {
    showToast("Enter a 4 to 6 digit numeric PIN.");
    return;
  }
  const saved = localStorage.getItem("cyntria_vault_pin");
  if (!saved) {
    localStorage.setItem("cyntria_vault_pin", pin);
    state.vaultUnlocked = true;
    state.safeMode = false;
    localStorage.setItem("cyntria_safe_mode", "false");
    $("pin-modal").classList.add("hidden");
    showToast("Vault PIN created & unlocked");
    loadHome();
    render();
  } else if (pin === saved) {
    state.vaultUnlocked = true;
    state.safeMode = false;
    localStorage.setItem("cyntria_safe_mode", "false");
    $("pin-modal").classList.add("hidden");
    showToast("Vault unlocked");
    loadHome();
    render();
  } else {
    showToast("Incorrect PIN");
  }
}

// ---------- Event Wiring ----------
let suggestTimer = null;
document.addEventListener("click", (e) => {
  const t = e.target;

  if (!t.closest("#nav-search-form")) {
    $("nav-suggest-pop")?.classList.add("hidden");
  }

  const navBtn = t.closest("[data-nav]");
  if (navBtn) {
    e.preventDefault();
    navigate(navBtn.dataset.nav);
    return;
  }

  if (t.closest("#brand-home")) { e.preventDefault(); navigate("home"); return; }
  if (t.closest("#header-library-btn")) { navigate("profile"); return; }
  if (t.closest("#dismiss-announcement")) { state.announcementDismissed = true; render(); return; }

  const scrollBtn = t.closest("[data-scroll-row]");
  if (scrollBtn) {
    const row = $(`row-${scrollBtn.dataset.scrollRow}`);
    if (row) row.scrollBy({ left: Number(scrollBtn.dataset.dir) * Math.max(360, row.clientWidth * 0.78), behavior: "smooth" });
    return;
  }

  const quickC = t.closest("[data-quick-country]");
  if (quickC) {
    state.browseCountry = quickC.dataset.quickCountry;
    state.browseCategory = "movies";
    state.browsePlatform = null;
    state.searchQuery = "";
    state.nav = "world";
    syncNavUI();
    loadExploreCatalog(1);
    return;
  }

  if (t.closest("#hero-prev")) {
    const len = Math.min(7, state.homeFeed?.banners?.length || 1);
    state.heroIdx = (state.heroIdx - 1 + len) % len;
    render();
    return;
  }
  if (t.closest("#hero-next")) {
    const len = Math.min(7, state.homeFeed?.banners?.length || 1);
    state.heroIdx = (state.heroIdx + 1) % len;
    render();
    return;
  }
  const dot = t.closest("[data-hero-dot]");
  if (dot) { state.heroIdx = Number(dot.dataset.heroDot); render(); return; }

  if (t.closest("#hero-watchlist-btn")) {
    const banners = state.homeFeed?.banners || [];
    const h = banners[state.heroIdx % Math.max(1, banners.length)];
    if (h) { LibraryStore.toggleWatchlist(h); render(); }
    return;
  }

  const mediaEl = t.closest("[data-open-media]");
  if (mediaEl) {
    const item = itemRegistry.get(mediaEl.dataset.openMedia);
    if (item) {
      $("staff-modal").classList.add("hidden");
      openMediaModal(item);
    }
    return;
  }

  const spEl = t.closest("[data-open-sports]");
  if (spEl) { openSportsModal(Number(spEl.dataset.openSports)); return; }

  const tvEl = t.closest("[data-open-tv]");
  if (tvEl) { openTvModal(tvEl.dataset.openTv); return; }

  const tvGrp = t.closest("[data-tv-group]");
  if (tvGrp) { state.tvGroup = tvGrp.dataset.tvGroup; render(); return; }
  if (t.closest("#tv-refresh-btn")) { loadTv(true); return; }

  const pickQ = t.closest("[data-pick-query]");
  if (pickQ) {
    state.searchQuery = pickQ.dataset.pickQuery;
    $("nav-search-input").value = state.searchQuery;
    $("nav-suggest-pop")?.classList.add("hidden");
    LibraryStore.addSearch(state.searchQuery);
    state.nav = "world";
    syncNavUI();
    loadExploreCatalog(1);
    return;
  }

  if (t.closest("#reset-filters-btn")) {
    state.searchQuery = "";
    $("nav-search-input").value = "";
    state.browseCountry = "All";
    state.browsePlatform = null;
    state.browseGenre = "All";
    state.browseYear = "All";
    loadExploreCatalog(1);
    return;
  }

  const countryBtn = t.closest("[data-country]");
  if (countryBtn) {
    state.browseCountry = countryBtn.dataset.country;
    state.browsePlatform = null;
    state.searchQuery = "";
    loadExploreCatalog(1);
    return;
  }

  const plat = t.closest("[data-platform]");
  if (plat) {
    state.browsePlatform = plat.dataset.platform || null;
    state.searchQuery = "";
    loadExploreCatalog(1);
    return;
  }

  if (t.closest("#explore-load-more")) { loadExploreCatalog(state.explorePage + 1); return; }

  const reelOpen = t.closest("[data-open-reel]");
  if (reelOpen) {
    const r = state.reels[Number(reelOpen.dataset.openReel)];
    if (r) {
      openMediaModal({
        id: r.subjectId || r.id,
        title: r.title,
        posterUrl: r.posterUrl,
        backdropUrl: r.posterUrl,
        detailPath: r.detailPath,
        source: "moviebox",
        mediaType: "MOVIE",
        description: r.description
      });
    }
    return;
  }

  if (t.closest("[data-reel-mute]")) {
    state.reelsMuted = !state.reelsMuted;
    document.querySelectorAll(".reel-slide video").forEach((v) => { v.muted = state.reelsMuted; });
    document.querySelectorAll("[data-reel-mute]").forEach((b) => { b.innerHTML = state.reelsMuted ? SVG.volOff : SVG.volOn; });
    return;
  }

  if (t.closest("#reels-retry-btn")) { loadReels(1); return; }

  const seg = t.closest("[data-prof-seg]");
  if (seg) { state.profileSegment = seg.dataset.profSeg; render(); return; }
  if (t.closest("#clear-history-btn")) { LibraryStore.clearHistory(); render(); return; }
  if (t.closest("#pwa-install-btn") && state.installPrompt) {
    state.installPrompt.prompt();
    state.installPrompt = null;
    return;
  }

  const th = t.closest("[data-pick-theme]");
  if (th) { setTheme(Number(th.dataset.pickTheme)); render(); return; }

  if (t.closest("#toggle-safe-mode")) {
    if (state.safeMode && localStorage.getItem("cyntria_vault_pin") && !state.vaultUnlocked) {
      openVaultFlow();
      return;
    }
    state.safeMode = !state.safeMode;
    localStorage.setItem("cyntria_safe_mode", String(state.safeMode));
    loadHome();
    render();
    return;
  }
  if (t.closest("#open-vault-btn")) { openVaultFlow(); return; }
  if (t.closest("#pin-close-btn") || t.closest("#pin-cancel-btn")) { $("pin-modal").classList.add("hidden"); return; }
  if (t.closest("#pin-submit-btn")) { submitPin(); return; }

  if (t.closest("#save-proxy-btn")) {
    setProxyBase($("custom-proxy-input")?.value || "");
    showToast("Proxy URL updated");
    return;
  }
  if (t.closest("#ping-server-btn")) {
    CyntriaApi.ping().then((res) => { state.pingResult = res; render(); });
    return;
  }

  // Modal controls
  if (t.closest("#player-close-btn")) { closeModal(true); return; }
  if (t.closest("#player-minimize-btn")) { minimizeModal(); return; }
  if (t.closest("#staff-close-btn")) { $("staff-modal").classList.add("hidden"); return; }
  if (t.closest("#mini-close-btn")) { e.stopPropagation(); closeModal(true); return; }
  if (t.closest("#mini-toggle-btn")) {
    e.stopPropagation();
    const v = $("player-video");
    if (v) v.paused ? v.play().catch(() => {}) : v.pause();
    updateMiniPlayer();
    return;
  }
  if (t.closest("#mini-player")) { restoreModal(); return; }

  if (t.closest("#retry-stream-btn") && state.modal) {
    const m = state.modal;
    const cur = m.streams[m.streamIdx];
    if (cur) m.failedUrls.add(cur.url);
    const next = m.streams.findIndex((s) => !m.failedUrls.has(s.url));
    m.streamIdx = next >= 0 ? next : 0;
    renderDetailBody();
    playCurrentStream();
    return;
  }

  const pickStream = t.closest("[data-pick-stream]");
  if (pickStream && state.modal) {
    state.modal.streamIdx = Number(pickStream.dataset.pickStream);
    renderDetailBody();
    playCurrentStream();
    return;
  }

  const pickSub = t.closest("[data-pick-sub]");
  if (pickSub && state.modal) {
    const idx = Number(pickSub.dataset.pickSub);
    state.modal.captionIdx = idx;
    const cap = idx >= 0 ? state.modal.captions[idx] : null;
    loadSubtitlesIntoOverlay(cap?.url || "", $("subtitle-overlay"));
    renderDetailBody();
    return;
  }

  const pickDub = t.closest("[data-pick-dub]");
  if (pickDub && state.modal?.detail?.dubVersions) {
    const dv = state.modal.detail.dubVersions[Number(pickDub.dataset.pickDub)];
    if (dv) openMediaModal({ ...state.modal.item, id: dv.subjectId, detailPath: dv.detailPath || state.modal.item.detailPath });
    return;
  }

  const pickSe = t.closest("[data-pick-season]");
  if (pickSe && state.modal) {
    state.modal.season = Number(pickSe.dataset.pickSeason);
    const firstEp = state.modal.detail?.seasons?.find((s) => s.seasonNumber === state.modal.season)?.episodes?.[0]?.episode || 1;
    state.modal.episode = firstEp;
    resolveAndPlayEpisode();
    return;
  }

  const pickEp = t.closest("[data-pick-ep]");
  if (pickEp && state.modal) {
    state.modal.season = Number(pickEp.dataset.epSe || state.modal.season || 1);
    state.modal.episode = Number(pickEp.dataset.pickEp);
    resolveAndPlayEpisode();
    return;
  }

  if (t.closest("#modal-watchlist-btn") && state.modal?.item) {
    LibraryStore.toggleWatchlist(state.modal.item);
    renderDetailBody();
    return;
  }
  if (t.closest("#modal-remind-btn") && state.modal?.item) {
    LibraryStore.toggleReminder(state.modal.item);
    renderDetailBody();
    return;
  }

  const staffCard = t.closest("[data-open-staff]");
  if (staffCard && state.modal?.detail?.cast) {
    const member = state.modal.detail.cast[Number(staffCard.dataset.openStaff)];
    if (member) openStaffModal(member);
    return;
  }
});

document.addEventListener("change", (e) => {
  const t = e.target;
  if (t.id === "profile-lang-select") {
    state.lang = t.value;
    localStorage.setItem("cyntria_lang", state.lang);
    loadHome();
  } else if (t.id === "browse-cat") {
    state.browseCategory = t.value;
    state.browsePlatform = null;
    loadExploreCatalog(1);
  } else if (t.id === "browse-genre") {
    state.browseGenre = t.value;
    state.browsePlatform = null;
    loadExploreCatalog(1);
  } else if (t.id === "browse-year") {
    state.browseYear = t.value;
    state.browsePlatform = null;
    loadExploreCatalog(1);
  }
});

document.addEventListener("input", (e) => {
  const t = e.target;
  if (t.id === "tv-search-input") {
    state.tvQuery = t.value;
    render();
    const inp = $("tv-search-input");
    if (inp) { inp.focus(); inp.setSelectionRange(inp.value.length, inp.value.length); }
  } else if (t.id === "nav-search-input") {
    clearTimeout(suggestTimer);
    const q = t.value.trim();
    const pop = $("nav-suggest-pop");
    if (q.length < 2) {
      pop?.classList.add("hidden");
      return;
    }
    suggestTimer = setTimeout(async () => {
      const list = await CyntriaApi.suggest(q, { lang: state.lang, safeMode: state.safeMode });
      if ($("nav-search-input")?.value.trim() === q && list.length && pop) {
        pop.innerHTML = list.map((s) => `<button type="button" class="suggest-item" data-pick-query="${esc(s)}">${esc(s)}</button>`).join("");
        pop.classList.remove("hidden");
      } else {
        pop?.classList.add("hidden");
      }
    }, 260);
  }
});

document.addEventListener("submit", (e) => {
  if (e.target.id === "nav-search-form") {
    e.preventDefault();
    const q = ($("nav-search-input")?.value || "").trim();
    if (!q) return;
    $("nav-suggest-pop")?.classList.add("hidden");
    state.searchQuery = q;
    LibraryStore.addSearch(q);
    state.nav = "world";
    syncNavUI();
    loadExploreCatalog(1);
  }
});

document.addEventListener("keydown", (e) => {
  if (e.key === "Escape") {
    $("nav-suggest-pop")?.classList.add("hidden");
    if (!$("pin-modal").classList.contains("hidden")) { $("pin-modal").classList.add("hidden"); return; }
    if (!$("staff-modal").classList.contains("hidden")) { $("staff-modal").classList.add("hidden"); return; }
    if (state.modal && !state.modal.minimized) { closeModal(true); return; }
  }
  if (!state.modal || state.modal.minimized) return;
  if (["INPUT", "TEXTAREA", "SELECT"].includes(document.activeElement?.tagName)) return;
  const v = $("player-video");
  if (!v) return;
  if (e.key === " ") { e.preventDefault(); v.paused ? v.play().catch(() => {}) : v.pause(); }
  else if (e.key === "f" || e.key === "F") { if (document.fullscreenElement) document.exitFullscreen().catch(() => {}); else v.requestFullscreen?.().catch(() => {}); }
  else if (e.key === "m" || e.key === "M") { v.muted = !v.muted; }
  else if (e.key === "ArrowRight") { v.currentTime = Math.min(v.duration || v.currentTime + 10, v.currentTime + 10); }
  else if (e.key === "ArrowLeft") { v.currentTime = Math.max(0, v.currentTime - 10); }
});

// ---------- Boot ----------
async function boot() {
  applyPalette(state.themeIdx);
  registerServiceWorker();

  const hash = window.location.hash.replace("#", "");
  if (["home", "movies", "series", "anime", "world", "tv", "shorts", "profile"].includes(hash)) {
    state.nav = hash;
  }
  syncNavUI();

  CyntriaApi.fetchRemoteConfig().then((cfg) => {
    if (cfg) {
      state.remoteConfig = cfg;
      if (state.nav === "home") render();
    }
  });
  CyntriaApi.getExploreMeta({ lang: state.lang, safeMode: state.safeMode }).then((meta) => {
    state.exploreMeta = meta;
    if (["movies", "series", "anime", "world"].includes(state.nav)) render();
  });

  await loadHome();
  if (["movies", "series", "anime", "world"].includes(state.nav)) navigate(state.nav);
  else if (state.nav === "tv") loadTv(false);
  else if (state.nav === "shorts") loadReels(1);
}

boot();
