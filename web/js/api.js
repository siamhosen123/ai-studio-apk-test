const MATURE_KEYWORDS = [
  "adult18plus", "18+", "(18)", "[18]", "hentai", "uncensored", "midnight", "erotic", "erotica",
  "porn", "xxx", "nsfw", "ecchi", "taboo charming", "bible black", "inbo", "overflow",
  "seduction", "seductive", "sensual", "nude", "naked", "nudity", "uncut", "unrated",
  "softcore", "hardcore", "lust", "hot web series", "bold web series", "adult web",
  "ullu", "kooku", "primeflix", "hotshots", "hotshot", "fliz", "rabbit movies", "hunters app",
  "besharams", "cineprime", "nuefliks", "voovi", "tadka prime", "triflicks", "atrangii",
  "bigshots", "hotx", "neonx", "mood x", "moodx", "jalva", "yessma", "kangan app",
  "18 plus", "adults only", "for adults"
];
const MATURE_RE = /\b(sex|sexy|sexual|adult|adults|bdsm|fetish|milf|nsfw|jav|av idol|r18|r-18|xxx)\b/i;

export const WORLD_COUNTRIES = [
  { id: "All", label: "All World" },
  { id: "United States", label: "Hollywood" },
  { id: "India", label: "Bollywood" },
  { id: "Bangladesh", label: "Bangla" },
  { id: "Korea", label: "K-Drama" },
  { id: "Japan", label: "Anime & JP" },
  { id: "China", label: "Chinese" },
  { id: "Turkey", label: "Turkish" },
  { id: "United Kingdom", label: "UK" },
  { id: "Spain", label: "Spanish" },
  { id: "France", label: "French" },
  { id: "Thailand", label: "Thai" },
  { id: "Indonesia", label: "Indonesian" },
  { id: "Pakistan", label: "Pakistani" }
];

export function isSafeText(text = "") {
  const lower = String(text).toLowerCase();
  if (MATURE_KEYWORDS.some((k) => lower.includes(k))) return false;
  return !MATURE_RE.test(lower);
}

export function getProxyBase() {
  return (localStorage.getItem("cyntria_proxy_base") || "").replace(/\/+$/, "");
}

export function setProxyBase(url) {
  localStorage.setItem("cyntria_proxy_base", (url || "").trim().replace(/\/+$/, ""));
}

export function proxiedUrl(targetUrl, headers = {}, downloadName = "") {
  if (!targetUrl) return "";
  const p = new URLSearchParams({ url: targetUrl });
  if (headers.Referer || headers.referer) p.set("ref", headers.Referer || headers.referer);
  if (headers["User-Agent"] || headers["user-agent"]) p.set("ua", headers["User-Agent"] || headers["user-agent"]);
  if (downloadName) {
    p.set("dl", "1");
    p.set("name", downloadName);
  }
  return `${getProxyBase()}/api/proxy?${p.toString()}`;
}

// Guarantees posters/backdrops load in browsers even when MovieBox CDNs block direct hotlinking
export function posterUrl(rawUrl) {
  if (!rawUrl || !rawUrl.startsWith("http")) return "";
  return proxiedUrl(rawUrl, { Referer: "https://movie-box.co/" });
}

// Fast in-memory cache so tab switches and re-opens are instant
const memCache = new Map();
function getMem(key) {
  const hit = memCache.get(key);
  if (!hit) return null;
  if (Date.now() > hit.exp) {
    memCache.delete(key);
    return null;
  }
  return hit.val;
}
function setMem(key, val, ttlMs = 180_000) {
  memCache.set(key, { val, exp: Date.now() + ttlMs });
}

async function mbFetch(action, params = {}) {
  const qs = new URLSearchParams({ action, ...params });
  const url = `${getProxyBase()}/api/mb?${qs.toString()}`;
  const res = await fetch(url);
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.json();
}

function firstNonBlank(obj, ...keys) {
  if (!obj || typeof obj !== "object") return "";
  for (const k of keys) {
    const v = obj[k];
    if (typeof v === "string") {
      const t = v.trim();
      if (t && t.toLowerCase() !== "null") return t;
    } else if (typeof v === "number" && Number.isFinite(v)) {
      return String(v);
    }
  }
  return "";
}

function extractImageUrl(obj, ...keys) {
  if (!obj || typeof obj !== "object") return "";
  for (const k of keys) {
    const v = obj[k];
    if (typeof v === "string" && v.trim().startsWith("http")) return v.trim();
    if (v && typeof v === "object") {
      const u = firstNonBlank(v, "url", "src", "image", "cover", "poster", "thumbnail", "high", "original");
      if (u.startsWith("http")) return u;
    }
  }
  return "";
}

function detectMediaType(obj) {
  const raw = firstNonBlank(obj, "subjectType", "type", "mediaType", "category", "contentType");
  if (raw === "1") return "MOVIE";
  if (raw === "2") return "SERIES";
  if (raw === "6") return "SHORT";
  const lower = (raw || firstNonBlank(obj, "genre", "genres")).toLowerCase();
  if (lower.includes("anime")) return "ANIME";
  if (lower.includes("drama") || lower.includes("kdrama")) return "DRAMA";
  if (lower.includes("short") || lower.includes("reel")) return "SHORT";
  if (lower.includes("tv") || lower.includes("series") || lower.includes("season") || lower.includes("show")) return "SERIES";
  return "MOVIE";
}

function cleanBrandTitle(t = "") {
  return String(t)
    .replace(/movie\s*box/gi, "Cyntria")
    .replace(/movie\s*link\s*bd/gi, "Cyntria");
}

export function parseMediaItem(obj) {
  if (!obj || typeof obj !== "object") return null;
  const title = firstNonBlank(obj, "title", "name", "subjectTitle", "movieTitle", "label");
  if (!title) return null;
  const id = firstNonBlank(obj, "subjectId", "id", "movieId", "slug", "detailPath", "url") || title;
  const poster = extractImageUrl(obj, "poster", "posterUrl", "cover", "coverUrl", "thumbnail", "thumb", "image", "img", "verticalCover", "pic");
  const backdrop = extractImageUrl(obj, "backdrop", "backdropUrl", "banner", "bannerUrl", "horizontalCover", "still", "cover") || poster;
  const ratingRaw = firstNonBlank(obj, "imdbRatingValue", "rating", "score", "imdb", "voteAverage");
  const rating = ratingRaw === "0" || ratingRaw === "0.0" ? "" : ratingRaw.slice(0, 4);
  const releaseDate = firstNonBlank(obj, "releaseDate", "release_date", "airDate", "date");
  let year = firstNonBlank(obj, "year", "releaseYear");
  if (!year && /^\d{4}/.test(releaseDate)) year = releaseDate.slice(0, 4);
  const genresRaw = firstNonBlank(obj, "genre", "genres");
  const genres = Array.isArray(obj.genres)
    ? obj.genres.map((g) => (typeof g === "string" ? g : firstNonBlank(g, "name", "title"))).filter(Boolean)
    : genresRaw.split(/[,/|]/).map((s) => s.trim()).filter(Boolean);

  return {
    id,
    title,
    posterUrl: poster,
    backdropUrl: backdrop,
    mediaType: detectMediaType(obj),
    source: "moviebox",
    year,
    rating,
    languageBadge: firstNonBlank(obj, "languageBadge", "lang", "audioLanguage", "countryName"),
    qualityBadge: firstNonBlank(obj, "qualityBadge", "quality", "definition", "tag"),
    genres,
    country: firstNonBlank(obj, "country", "countryName", "area"),
    releaseDate,
    detailPath: firstNonBlank(obj, "detailPath", "path", "slug"),
    description: firstNonBlank(obj, "description", "overview", "synopsis", "intro")
  };
}

function collectMediaArray(root, safeMode) {
  const out = [];
  const seen = new Set();

  const pushRows = (arr) => {
    if (!Array.isArray(arr)) return;
    for (const row of arr) {
      const target = row?.subject || row?.item || row;
      const item = parseMediaItem(target);
      if (!item) continue;
      if (safeMode && !isSafeText(`${item.title} ${item.detailPath} ${item.genres.join(" ")}`)) continue;
      const k = `${item.id.toLowerCase()}:${item.title.toLowerCase()}`;
      if (!seen.has(k)) {
        seen.add(k);
        out.push(item);
      }
    }
  };

  const walk = (node, depth = 0) => {
    if (!node || depth > 5) return;
    if (Array.isArray(node)) {
      pushRows(node);
      return;
    }
    if (typeof node === "object") {
      for (const k of ["subjectList", "items", "subjects", "results", "list", "movies", "series", "records", "catalog"]) {
        if (Array.isArray(node[k]) && node[k].length) pushRows(node[k]);
      }
      if (Array.isArray(node.monthList)) {
        for (const m of node.monthList) {
          if (Array.isArray(m?.subjects)) pushRows(m.subjects);
        }
      }
      if (node.data && typeof node.data === "object") walk(node.data, depth + 1);
    }
  };

  walk(root, 0);
  return out;
}

function parseSports(root) {
  const data = root?.data ?? root;
  const arr = data?.matchList || data?.liveList || data?.matches || data?.list || data?.items || (Array.isArray(data) ? data : []);
  return arr.map((m, i) => {
    const homeTeam = firstNonBlank(m, "homeName", "homeTeam", "team1", "home") || m?.home?.name || "Team A";
    const awayTeam = firstNonBlank(m, "awayName", "awayTeam", "team2", "away") || m?.away?.name || "Team B";
    const hScore = firstNonBlank(m, "homeScore", "score1");
    const aScore = firstNonBlank(m, "awayScore", "score2");
    const scoreText = hScore && aScore ? `${hScore} - ${aScore}` : firstNonBlank(m, "scoreText", "score") || "VS";
    const statusText = firstNonBlank(m, "statusText", "matchStatus", "status", "timeDesc") || "Live";
    const streamUrl = firstNonBlank(m, "playUrl", "streamUrl", "liveUrl", "m3u8", "url");
    return {
      id: firstNonBlank(m, "id", "matchId") || `sp_${i}`,
      league: firstNonBlank(m, "leagueName", "league", "competition", "tournament") || "Live Sports",
      homeTeam,
      awayTeam,
      homeLogo: extractImageUrl(m, "homeLogo", "homeAvatar", "team1Logo"),
      awayLogo: extractImageUrl(m, "awayLogo", "awayAvatar", "team2Logo"),
      scoreText,
      statusText,
      isLive: /live|playing|1h|2h|ht/i.test(statusText) || m?.isLive === true,
      streamUrl
    };
  });
}

function parseHomeBundle(bundle, safeMode) {
  const homeRoot = bundle?.home?.data ?? bundle?.home ?? {};
  const ops = Array.isArray(homeRoot.operatingList) ? homeRoot.operatingList : [];
  let banners = [];
  const sections = [];

  for (let i = 0; i < ops.length; i++) {
    const op = ops[i];
    const type = String(op.type || "").toUpperCase();
    const opTitle = cleanBrandTitle(firstNonBlank(op, "title", "name", "heading"));
    if (type === "BANNER" || Array.isArray(op.banner?.items)) {
      const bItems = op.banner?.items || op.items || [];
      for (const b of bItems) {
        const sub = b.subject ? { ...b.subject } : b;
        const item = parseMediaItem(sub);
        if (!item) continue;
        const bImg = extractImageUrl(b, "image", "banner", "backdrop", "cover", "poster") || item.backdropUrl;
        item.backdropUrl = bImg || item.posterUrl;
        if (!item.posterUrl) item.posterUrl = bImg;
        if (!safeMode || isSafeText(item.title)) banners.push(item);
      }
      if (type === "BANNER") continue;
    }
    const list = op.subjects || op.items || op.subjectList || op.customData?.items || [];
    if (Array.isArray(list) && list.length) {
      const items = [];
      for (const raw of list) {
        const item = parseMediaItem(raw?.subject || raw);
        if (item && (!safeMode || isSafeText(`${item.title} ${item.genres.join(" ")}`))) {
          items.push(item);
        }
      }
      if (items.length) {
        sections.push({
          id: firstNonBlank(op, "id", "opId") || `sec_${i}`,
          title: opTitle || "Featured Picks",
          items
        });
      }
    }
  }

  const trending = collectMediaArray(bundle?.trending, safeMode);
  const ranking = collectMediaArray(bundle?.ranking, safeMode);
  const upcoming = collectMediaArray(bundle?.upcoming, safeMode);
  const sportsMatches = parseSports(bundle?.sports);

  if (!banners.length) banners = (trending.length ? trending : sections[0]?.items || []).slice(0, 7);
  if (!sections.length && trending.length) {
    sections.push({ id: "trending_sec", title: "Trending Worldwide", items: trending });
  }
  return { banners: banners.slice(0, 8), sections, sportsMatches, upcomingItems: upcoming, trendingItems: trending, rankingItems: ranking };
}

export const CyntriaApi = {
  async ping() {
    try {
      return await mbFetch("ping");
    } catch {
      return { online: false, latencyMs: 0 };
    }
  },

  async fetchRemoteConfig() {
    const cached = getMem("remote_cfg");
    if (cached) return cached;
    const ts = Math.floor(Date.now() / 60000);
    const urls = [
      `https://cyntria-web.onrender.com/api/config?t=${ts}`,
      `https://raw.githubusercontent.com/siamhosen123/cyntria-apk/main/console/app-config.json?t=${ts}`
    ];
    for (const u of urls) {
      try {
        const r = await fetch(proxiedUrl(u));
        if (r.ok) {
          const cfg = await r.json();
          setMem("remote_cfg", cfg, 180_000);
          return cfg;
        }
      } catch {}
    }
    return null;
  },

  getCachedHomeSnapshot(lang = "en", safeMode = true) {
    try {
      const raw = localStorage.getItem(`cyntria_home_v2_${lang}_${safeMode}`);
      if (!raw) return null;
      const parsed = JSON.parse(raw);
      return parsed?.feed || null;
    } catch {
      return null;
    }
  },

  async getHome({ lang = "en", safeMode = true, force = false } = {}) {
    const key = `home_${lang}_${safeMode}`;
    if (!force) {
      const mem = getMem(key);
      if (mem) return mem;
    }
    const bundle = await mbFetch("home", { lang }).catch(() => null);
    const feed = parseHomeBundle(bundle || {}, safeMode);
    if (feed.banners.length || feed.sections.length) {
      setMem(key, feed, 180_000);
      try {
        localStorage.setItem(`cyntria_home_v2_${lang}_${safeMode}`, JSON.stringify({ ts: Date.now(), feed }));
      } catch {}
    }
    return feed;
  },

  async getCategoryTab(tab, page = 1, { lang = "en", safeMode = true, country = "" } = {}) {
    const key = `cat_${tab}_${country}_${page}_${lang}_${safeMode}`;
    const mem = getMem(key);
    if (mem) return mem;

    let res = [];
    if (tab === "Upcoming") {
      res = collectMediaArray(await mbFetch("upcoming", { page, lang }).catch(() => null), safeMode);
    } else if (tab === "Hindi Dubbed") {
      res = collectMediaArray(await mbFetch("search", { q: "[Hindi]", page, lang }).catch(() => null), safeMode).filter((i) => i.mediaType !== "SHORT");
    } else if (tab === "Bangla Dubbed") {
      const [b1, b2] = await Promise.all([
        mbFetch("search", { q: "Bangla", page, lang }).catch(() => null),
        mbFetch("search", { q: "[Bengali]", page, lang }).catch(() => null)
      ]);
      const seen = new Set();
      res = [...collectMediaArray(b1, safeMode), ...collectMediaArray(b2, safeMode)].filter((i) => i.mediaType !== "SHORT" && !seen.has(i.id) && seen.add(i.id));
    } else if (tab === "Anime") {
      res = collectMediaArray(await mbFetch("filter", { category: "anime", page, lang, country: country || "Japan" }).catch(() => null), safeMode);
    } else if (tab === "Dramas") {
      res = collectMediaArray(await mbFetch("filter", { category: "tv", genre: "Drama", page, lang, country }).catch(() => null), safeMode);
    } else if (tab === "Series") {
      res = collectMediaArray(await mbFetch("filter", { category: "tv", page, lang, country }).catch(() => null), safeMode);
    } else {
      res = collectMediaArray(await mbFetch("filter", { category: "movies", page, lang, country }).catch(() => null), safeMode);
    }
    if (res.length) setMem(key, res, 180_000);
    return res;
  },

  async getExploreMeta({ lang = "en", safeMode = true } = {}) {
    const key = `meta_${lang}_${safeMode}`;
    const mem = getMem(key);
    if (mem) return mem;

    const [hot, opts] = await Promise.all([
      mbFetch("hotSearch", { lang }).catch(() => null),
      mbFetch("filterOptions", { lang }).catch(() => null)
    ]);
    const hotRaw = hot?.data?.everyoneSearch || hot?.data?.items || hot?.data?.list || [];
    const hotSearches = hotRaw
      .map((x) => (typeof x === "string" ? x : firstNonBlank(x, "title", "keyword", "word", "name")))
      .filter((s) => s && (!safeMode || isSafeText(s)));

    const fData = opts?.data || {};
    const genres = Array.isArray(fData.genres) && fData.genres.length
      ? fData.genres.map((g) => (typeof g === "string" ? g : firstNonBlank(g, "name", "title"))).filter(Boolean)
      : ["Action", "Adventure", "Animation", "Comedy", "Crime", "Documentary", "Drama", "Fantasy", "Horror", "Mystery", "Romance", "Sci-Fi", "Thriller"];
    const years = Array.isArray(fData.years) && fData.years.length
      ? fData.years.map((y) => String(typeof y === "object" ? firstNonBlank(y, "year", "name") : y)).filter(Boolean)
      : ["2026", "2025", "2024", "2023", "2022", "2021", "2020", "2019", "2018"];

    const out = { hotSearches, genres, years };
    setMem(key, out, 600_000);
    return out;
  },

  async suggest(q, { lang = "en", safeMode = true } = {}) {
    const r = await mbFetch("suggest", { q, lang }).catch(() => null);
    const items = r?.data?.items || r?.data?.list || [];
    return items
      .map((x) => (typeof x === "string" ? x : firstNonBlank(x, "keyword", "word", "title", "name")))
      .filter((s) => s && (!safeMode || isSafeText(s)))
      .slice(0, 8);
  },

  async search(q, { page = 1, lang = "en", safeMode = true } = {}) {
    const key = `search_${q}_${page}_${lang}_${safeMode}`;
    const mem = getMem(key);
    if (mem) return mem;
    const r = await mbFetch("search", { q, page, lang }).catch(() => null);
    const list = collectMediaArray(r, safeMode);
    if (list.length) setMem(key, list, 120_000);
    return list;
  },

  async browseCatalog({ category = "movies", genre = "All", year = "All", country = "All", platform = null, page = 1, lang = "en", safeMode = true } = {}) {
    const key = `browse_${category}_${genre}_${year}_${country}_${platform}_${page}_${lang}_${safeMode}`;
    const mem = getMem(key);
    if (mem) return mem;

    const raw = platform
      ? await mbFetch("platform", { platform, page, lang }).catch(() => null)
      : await mbFetch("filter", { category, genre, year, country, page, lang }).catch(() => null);

    const list = collectMediaArray(raw, safeMode);
    if (list.length) setMem(key, list, 180_000);
    return list;
  },

  async getReels(page = 1, { lang = "en", safeMode = true } = {}) {
    const res = await mbFetch("reels", { page, lang }).catch(() => null);
    const listA = res?.trending?.data?.items || res?.trending?.data?.subjectList || [];
    const listB = res?.upcoming?.data?.items || res?.upcoming?.data?.subjectList || [];
    const out = [];
    const seen = new Set();
    for (const raw of [...listA, ...listB]) {
      const sub = raw?.subject || raw;
      const title = firstNonBlank(sub, "title", "name");
      if (!title || (safeMode && !isSafeText(title))) continue;
      const trailer = sub?.trailer || {};
      const videoUrl = firstNonBlank(trailer, "videoAddress", "url", "playUrl") || firstNonBlank(sub, "trailerUrl", "videoUrl");
      const vUrl = typeof videoUrl === "object" ? firstNonBlank(videoUrl, "url") : videoUrl;
      const realVideo = vUrl.startsWith("http") ? vUrl : trailer?.videoAddress?.url || "";
      if (!realVideo || !realVideo.startsWith("http") || seen.has(realVideo)) continue;
      seen.add(realVideo);
      out.push({
        id: firstNonBlank(sub, "subjectId", "id") || realVideo,
        subjectId: firstNonBlank(sub, "subjectId", "id"),
        title,
        description: firstNonBlank(sub, "description", "intro"),
        videoUrl: realVideo,
        posterUrl: extractImageUrl(sub, "cover", "poster", "posterUrl"),
        detailPath: firstNonBlank(sub, "detailPath", "path"),
        category: "Trailer"
      });
    }
    return out;
  },

  async getDetail(item, { lang = "en", safeMode = true } = {}) {
    const key = `detail_${item.id}_${lang}_${safeMode}`;
    const mem = getMem(key);
    if (mem) return mem;

    const res = await mbFetch("detail", { subjectId: item.id, detailPath: item.detailPath || "movie", lang }).catch(() => null);
    const dData = res?.detail?.data || {};
    const sub = dData.subject || dData || {};
    const native = res?.native || {};
    const synopsis = firstNonBlank(sub, "description", "overview") || firstNonBlank(native, "description", "overview") || item.description;
    const durSec = Number(sub.duration || sub.durationSeconds || native.durationSeconds || 0);
    const durationText = durSec > 0 ? `${Math.round(durSec / 60)} min` : "";

    const rawSeasons = dData?.resource?.seasons || sub?.seasons || [];
    let seasons = [];
    if (Array.isArray(rawSeasons) && rawSeasons.length) {
      const validSeasons = rawSeasons.filter((s) => Number(s.se || s.season || 0) > 0 || Number(s.maxEp || s.episodeCount || 0) > 0 || (Array.isArray(s.episodes) && s.episodes.length > 0));
      seasons = validSeasons.map((s, idx) => {
        const seNum = Math.max(1, Number(s.se || s.season || idx + 1));
        const maxEp = Number(s.maxEp || s.episodeCount || (Array.isArray(s.episodes) ? s.episodes.length : 1));
        const eps = Array.isArray(s.episodes) && s.episodes.length
          ? s.episodes.map((e, eIdx) => ({
              season: seNum,
              episode: Number(e.ep || e.episode || eIdx + 1),
              title: firstNonBlank(e, "title", "name") || `Episode ${eIdx + 1}`
            }))
          : Array.from({ length: Math.max(1, maxEp) }, (_, eIdx) => ({
              season: seNum,
              episode: eIdx + 1,
              title: `Episode ${eIdx + 1}`
            }));
        return { seasonNumber: seNum, title: `Season ${seNum}`, episodes: eps };
      });
    } else if (Number(native.seNum || 0) > 0 || item.mediaType === "SERIES" || item.mediaType === "ANIME" || item.mediaType === "DRAMA") {
      const seNum = Math.max(1, Number(native.seNum || 1));
      const totalEp = Number(native?.resourceDetectors?.[0]?.totalEpisode || 12);
      const perSe = seNum === 1 ? Math.max(totalEp, 12) : Math.max(8, Math.ceil(totalEp / seNum));
      seasons = Array.from({ length: seNum }, (_, i) => ({
        seasonNumber: i + 1,
        title: `Season ${i + 1}`,
        episodes: Array.from({ length: perSe }, (__, j) => ({ season: i + 1, episode: j + 1, title: `Episode ${j + 1}` }))
      }));
    }

    const stars = dData.stars || sub.staffList || [];
    const cast = Array.isArray(stars)
      ? stars.slice(0, 18).map((c, idx) => ({
          id: firstNonBlank(c, "staffId", "id") || `c_${idx}`,
          name: firstNonBlank(c, "name", "staffName"),
          role: firstNonBlank(c, "character", "role", "job"),
          avatarUrl: extractImageUrl(c, "avatarUrl", "avatar", "photo", "headImg")
        })).filter((c) => c.name)
      : [];

    const rawDubs = dData?.dubs || sub?.dubs || native?.dubs || [];
    const dubVersions = Array.isArray(rawDubs)
      ? rawDubs.map((d) => ({
          subjectId: firstNonBlank(d, "subjectId", "id"),
          detailPath: firstNonBlank(d, "detailPath"),
          label: firstNonBlank(d, "lanName", "language", "name")
        })).filter((d) => d.subjectId && d.label)
      : [];

    const related = collectMediaArray(res?.related, safeMode);
    const mergedItem = {
      ...item,
      posterUrl: item.posterUrl || extractImageUrl(sub, "poster", "cover"),
      backdropUrl: item.backdropUrl || extractImageUrl(sub, "backdrop", "cover", "poster")
    };
    const out = { item: mergedItem, synopsis, durationText, seasons, cast, dubVersions, related };
    setMem(key, out, 300_000);
    return out;
  },

  async getStreams(item, season = 0, episode = 0, { lang = "en" } = {}) {
    const res = await mbFetch("streams", {
      subjectId: item.id,
      detailPath: item.detailPath || "movie",
      se: String(season),
      ep: String(episode),
      lang
    }).catch(() => null);

    const parseStreamList = (root, tag) => {
      const d = root?.data || {};
      const list = d.streams || d.list || [];
      const streams = [];
      for (let i = 0; i < list.length; i++) {
        const s = list[i];
        const url = firstNonBlank(s, "url", "playUrl", "src");
        if (!url.startsWith("http")) continue;
        const q = firstNonBlank(s, "resolutions", "quality", "definition") || "HD";
        streams.push({
          id: `${tag}_${i}`,
          label: `${q} • ${tag}`,
          quality: q,
          url,
          format: url.includes(".m3u8") ? "HLS" : "MP4",
          headers: { Referer: "https://movie-box.co/" }
        });
      }
      const caps = (d.captions || []).map((c, idx) => ({
        id: firstNonBlank(c, "id") || `cap_${idx}`,
        language: firstNonBlank(c, "lan", "lang", "language") || "en",
        label: firstNonBlank(c, "lanName", "label", "name", "lan") || "Subtitle",
        url: firstNonBlank(c, "url", "src")
      })).filter((c) => c.url.startsWith("http"));
      return { streams, captions: caps };
    };

    const p = parseStreamList(res?.play, "Stream");
    const dl = parseStreamList(res?.download, "Fast CDN");
    const seenS = new Set();
    const seenC = new Set();
    const streams = [...p.streams, ...dl.streams].filter((s) => !seenS.has(s.url) && seenS.add(s.url));
    const captions = [...p.captions, ...dl.captions].filter((c) => !seenC.has(c.url) && seenC.add(c.url));
    return { streams, captions };
  },

  async getStaffDetail(member, { safeMode = true } = {}) {
    if (/^\d+$/.test(member.id)) {
      const res = await mbFetch("staff", { staffId: member.id }).catch(() => null);
      const bio = firstNonBlank(res?.info?.data || {}, "intro", "bio", "description");
      const works = collectMediaArray(res?.works, safeMode);
      return { member, bio, works };
    }
    const works = await this.search(member.name, { safeMode });
    return { member, bio: "", works };
  }
};

// LocalStorage Persistence
const readJson = (k, def) => {
  try { return JSON.parse(localStorage.getItem(k) || "null") ?? def; } catch { return def; }
};
const writeJson = (k, v) => localStorage.setItem(k, JSON.stringify(v));

export const LibraryStore = {
  getWatchlist: () => readJson("cyntria_watchlist", []),
  isInWatchlist: (item) => readJson("cyntria_watchlist", []).some((x) => x.id === item.id),
  toggleWatchlist(item) {
    const list = this.getWatchlist();
    const idx = list.findIndex((x) => x.id === item.id);
    if (idx >= 0) list.splice(idx, 1);
    else list.unshift(item);
    writeJson("cyntria_watchlist", list);
    return list;
  },
  getHistory: () => readJson("cyntria_history", []),
  updateHistory(item, season, episode, positionSeconds, durationSeconds) {
    if (!positionSeconds || positionSeconds < 3) return;
    const list = this.getHistory().filter((x) => x.id !== item.id);
    list.unshift({ id: item.id, item, season, episode, positionSeconds, durationSeconds, updatedAt: Date.now() });
    writeJson("cyntria_history", list.slice(0, 40));
  },
  clearHistory: () => writeJson("cyntria_history", []),
  getReminders: () => readJson("cyntria_reminders", []),
  isReminded: (item) => readJson("cyntria_reminders", []).some((x) => x.id === item.id),
  toggleReminder(item) {
    const list = this.getReminders();
    const idx = list.findIndex((x) => x.id === item.id);
    if (idx >= 0) list.splice(idx, 1);
    else list.unshift(item);
    writeJson("cyntria_reminders", list);
    return list;
  },
  getSearchHistory: () => readJson("cyntria_searches", []),
  addSearch(q) {
    const clean = (q || "").trim();
    if (clean.length < 2) return;
    const list = this.getSearchHistory().filter((x) => x.toLowerCase() !== clean.toLowerCase());
    list.unshift(clean);
    writeJson("cyntria_searches", list.slice(0, 12));
  }
};

export async function loadSubtitles(url) {
  try {
    const res = await fetch(proxiedUrl(url, { Referer: "https://movie-box.co/" }));
    if (!res.ok) return [];
    const text = await res.text();
    const blocks = text.replace(/\r\n/g, "\n").replace(/\r/g, "\n").split("\n\n");
    const toSec = (raw) => {
      const p = raw.trim().replace(",", ".").split(":");
      if (p.length === 3) return Number(p[0]) * 3600 + Number(p[1]) * 60 + Number(p[2]);
      if (p.length === 2) return Number(p[0]) * 60 + Number(p[1]);
      return 0;
    };
    const cues = [];
    for (const blk of blocks) {
      const lines = blk.split("\n").map((l) => l.trim()).filter(Boolean);
      const arrow = lines.findIndex((l) => l.includes("-->"));
      if (arrow < 0) continue;
      const [s, eRaw] = lines[arrow].split("-->");
      const e = (eRaw || "").trim().split(/\s+/)[0];
      const start = toSec(s);
      const end = toSec(e);
      const txt = lines.slice(arrow + 1).join("\n").replace(/<[^>]+>/g, "").trim();
      if (txt && end > start) cues.push({ start, end, text: txt });
    }
    return cues;
  } catch {
    return [];
  }
}
