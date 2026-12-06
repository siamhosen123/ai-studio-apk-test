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

export function parseMediaItem(obj, defaultSource = "moviebox") {
  if (!obj || typeof obj !== "object") return null;
  const title = firstNonBlank(obj, "title", "name", "subjectTitle", "movieTitle", "label");
  if (!title) return null;
  const id = firstNonBlank(obj, "subjectId", "id", "movieId", "slug", "detailPath", "url") || title;
  const posterUrl = extractImageUrl(obj, "poster", "posterUrl", "cover", "coverUrl", "thumbnail", "thumb", "image", "img", "verticalCover", "pic");
  let backdropUrl = extractImageUrl(obj, "backdrop", "backdropUrl", "banner", "bannerUrl", "horizontalCover", "still", "cover");
  if (!backdropUrl) backdropUrl = posterUrl;
  const ratingRaw = firstNonBlank(obj, "imdbRatingValue", "rating", "score", "imdb", "voteAverage");
  const rating = ratingRaw === "0" || ratingRaw === "0.0" ? "" : ratingRaw.slice(0, 5);
  const releaseDate = firstNonBlank(obj, "releaseDate", "release_date", "airDate", "date");
  let year = firstNonBlank(obj, "year", "releaseYear");
  if (!year && /^\d{4}/.test(releaseDate)) year = releaseDate.slice(0, 4);
  const genresRaw = firstNonBlank(obj, "genre", "genres");
  const genres = Array.isArray(obj.genres)
    ? obj.genres.filter(Boolean)
    : genresRaw.split(",").map((s) => s.trim()).filter(Boolean);

  return {
    id,
    title,
    posterUrl,
    backdropUrl,
    mediaType: detectMediaType(obj),
    source: firstNonBlank(obj, "source", "provider", "site") || defaultSource,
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
  const data = root?.data ?? root;
  const candidates =
    data?.items ||
    data?.list ||
    data?.subjectList ||
    data?.results ||
    data?.records ||
    (Array.isArray(data) ? data : []);
  const out = [];
  const seen = new Set();
  for (const row of candidates) {
    const item = parseMediaItem(row?.subject || row);
    if (!item) continue;
    if (safeMode && !isSafeText(`${item.title} ${item.genres.join(" ")}`)) continue;
    if (!seen.has(item.id)) {
      seen.add(item.id);
      out.push(item);
    }
  }
  return out;
}

function parseSports(root) {
  const data = root?.data ?? root;
  const arr = data?.matchList || data?.list || data?.items || (Array.isArray(data) ? data : []);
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
    const opTitle = firstNonBlank(op, "title", "name");
    if (type === "BANNER" && Array.isArray(op.banner?.items)) {
      for (const b of op.banner.items) {
        const sub = b.subject ? { ...b, ...b.subject } : b;
        const item = parseMediaItem(sub);
        if (item && (!safeMode || isSafeText(item.title))) banners.push(item);
      }
      continue;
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
          title: opTitle || "Featured",
          items
        });
      }
    }
  }

  const trending = collectMediaArray(bundle?.trending, safeMode);
  const ranking = collectMediaArray(bundle?.ranking, safeMode);
  const upcoming = collectMediaArray(bundle?.upcoming, safeMode);
  const sportsMatches = parseSports(bundle?.sports);

  if (!banners.length) banners = trending.slice(0, 6);
  if (!sections.length && trending.length) {
    sections.push({ id: "trending_sec", title: "Trending Now", items: trending });
  }
  return { banners, sections, sportsMatches, upcomingItems: upcoming, trendingItems: trending, rankingItems: ranking };
}

// Server 2 Client (proxied via /api/mb?action=s2 to prevent CORS)
let server2Base = "https://cinedor-server2.khanbhai19u.workers.dev";

export function updateServer2Base(raw = "") {
  const first = raw
    .split(/[, \n;]+/)
    .map((s) => s.trim().replace(/\/+$/, ""))
    .find((s) => s.startsWith("https://"));
  if (first) server2Base = first;
}

async function callServer2(path) {
  try {
    return await mbFetch("s2", { base: server2Base, path });
  } catch {
    try {
      const r = await fetch(`${server2Base}${path}`);
      if (r.ok) return r.json();
    } catch {}
    return null;
  }
}

function parseServer2Items(json, safeMode) {
  const arr = Array.isArray(json?.items) ? json.items : [];
  const out = [];
  const seen = new Set();
  for (const o of arr) {
    const path = firstNonBlank(o, "path");
    const title = firstNonBlank(o, "title");
    if (!path || !title) continue;
    if (safeMode && !isSafeText(title)) continue;
    if (seen.has(path)) continue;
    seen.add(path);
    const isSeries = !path.startsWith("/movie/") && (/^\/(series|drama|anime)\//.test(path) || /season|episode|\bS\d+/i.test(title));
    const ym = title.match(/(19|20)\d{2}/);
    out.push({
      id: path,
      title,
      posterUrl: firstNonBlank(o, "poster"),
      backdropUrl: firstNonBlank(o, "poster"),
      mediaType: isSeries ? "SERIES" : "MOVIE",
      source: "movielinkbd",
      year: ym ? ym[0] : "",
      rating: "",
      languageBadge: "Server 2",
      qualityBadge: "",
      genres: [],
      detailPath: path,
      description: ""
    });
  }
  return out;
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
    const ts = Math.floor(Date.now() / 30000);
    const urls = [
      `https://cyntria-web.onrender.com/api/config?t=${ts}`,
      `https://raw.githubusercontent.com/siamhosen123/cyntria-apk/main/console/app-config.json?t=${ts}`
    ];
    for (const u of urls) {
      try {
        const r = await fetch(proxiedUrl(u));
        if (r.ok) {
          const cfg = await r.json();
          if (cfg?.server2Url) updateServer2Base(cfg.server2Url);
          return cfg;
        }
      } catch {}
    }
    return null;
  },

  async getHome({ lang = "en", safeMode = true, source = "all" } = {}) {
    const [bundle, s2Json] = await Promise.all([
      mbFetch("home", { lang }).catch(() => null),
      callServer2("/home")
    ]);
    const feed = parseHomeBundle(bundle || {}, safeMode);
    const s2Items = parseServer2Items(s2Json, safeMode);
    if (s2Items.length) {
      const s2Sec = { id: "s2_fresh", title: "Fresh Server 2 Picks", items: s2Items };
      if (source === "movielinkbd") {
        feed.sections = [s2Sec];
        feed.banners = s2Items.slice(0, 6);
      } else if (source === "all") {
        feed.sections.splice(Math.min(1, feed.sections.length), 0, s2Sec);
      }
    }
    return feed;
  },

  async getCategoryTab(tab, page = 1, { lang = "en", safeMode = true } = {}) {
    if (tab === "Upcoming") {
      const r = await mbFetch("upcoming", { page, lang }).catch(() => null);
      return collectMediaArray(r, safeMode);
    }
    if (tab === "Hindi Dubbed") {
      const r = await mbFetch("search", { q: "[Hindi]", page, lang }).catch(() => null);
      return collectMediaArray(r, safeMode).filter((i) => i.mediaType !== "SHORT");
    }
    if (tab === "Bangla Dubbed") {
      const [b1, b2] = await Promise.all([
        mbFetch("search", { q: "Bangla", page, lang }).catch(() => null),
        mbFetch("search", { q: "[Bengali]", page, lang }).catch(() => null)
      ]);
      const merged = [...collectMediaArray(b1, safeMode), ...collectMediaArray(b2, safeMode)];
      const seen = new Set();
      return merged.filter((i) => i.mediaType !== "SHORT" && !seen.has(i.id) && seen.add(i.id));
    }
    if (tab === "Anime") return collectMediaArray(await mbFetch("filter", { category: "anime", page, lang, country: "Japan" }).catch(() => null), safeMode);
    if (tab === "Dramas") return collectMediaArray(await mbFetch("filter", { category: "tv", genre: "Drama", page, lang }).catch(() => null), safeMode);
    if (tab === "Series") return collectMediaArray(await mbFetch("filter", { category: "tv", page, lang }).catch(() => null), safeMode);
    return collectMediaArray(await mbFetch("filter", { category: "movies", page, lang }).catch(() => null), safeMode);
  },

  async getExploreMeta({ lang = "en", safeMode = true } = {}) {
    const [hot, opts] = await Promise.all([
      mbFetch("hotSearch", { lang }).catch(() => null),
      mbFetch("filterOptions", { lang }).catch(() => null)
    ]);
    const hotRaw = hot?.data?.everyoneSearch || hot?.data?.items || hot?.data?.list || [];
    const hotSearches = hotRaw
      .map((x) => (typeof x === "string" ? x : firstNonBlank(x, "title", "keyword", "word", "name")))
      .filter((s) => s && (!safeMode || isSafeText(s)));

    const fData = opts?.data || {};
    const genres = Array.isArray(fData.genres)
      ? fData.genres.map((g) => (typeof g === "string" ? g : firstNonBlank(g, "name", "title"))).filter(Boolean)
      : ["Action", "Drama", "Anime", "Sci-Fi", "Thriller", "Comedy", "Romance", "Horror", "Fantasy"];
    const years = Array.isArray(fData.years)
      ? fData.years.map((y) => String(typeof y === "object" ? firstNonBlank(y, "year", "name") : y)).filter(Boolean)
      : ["2026", "2025", "2024", "2023", "2022", "2021", "2020"];

    return { hotSearches, genres, years };
  },

  async suggest(q, { lang = "en", safeMode = true } = {}) {
    const r = await mbFetch("suggest", { q, lang }).catch(() => null);
    const items = r?.data?.items || r?.data?.list || [];
    return items
      .map((x) => (typeof x === "string" ? x : firstNonBlank(x, "keyword", "word", "title", "name")))
      .filter((s) => s && (!safeMode || isSafeText(s)))
      .slice(0, 8);
  },

  async search(q, { page = 1, lang = "en", safeMode = true, source = "all" } = {}) {
    const [r1, s2Json] = await Promise.all([
      source === "movielinkbd" ? null : mbFetch("search", { q, page, lang }).catch(() => null),
      source === "moviebox" ? null : callServer2(`/search?q=${encodeURIComponent(q)}`)
    ]);
    const list1 = collectMediaArray(r1, safeMode);
    const list2 = parseServer2Items(s2Json, safeMode);
    const merged = source === "movielinkbd" ? list2 : source === "moviebox" ? list1 : [...list1, ...list2];
    const seen = new Set();
    return merged.filter((i) => {
      const k = `${i.source}:${i.id}`;
      if (seen.has(k)) return false;
      seen.add(k);
      return true;
    });
  },

  async browseCatalog({ category = "movies", genre = "All", year = "All", platform = null, page = 1, lang = "en", safeMode = true, source = "all" } = {}) {
    if (platform) {
      return collectMediaArray(await mbFetch("platform", { platform, page, lang }).catch(() => null), safeMode);
    }
    if (source === "movielinkbd") {
      const s2 = await callServer2(`/list?page=${page}`);
      return parseServer2Items(s2, safeMode);
    }
    return collectMediaArray(await mbFetch("filter", { category, genre, year, page, lang }).catch(() => null), safeMode);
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
    if (item.source === "movielinkbd") {
      const path = item.detailPath || item.id;
      const j = await callServer2(`/detail?path=${encodeURIComponent(path)}`);
      if (!j || j.error) return { item, synopsis: "", seasons: [], cast: [], dubVersions: [], streams: [], related: [] };
      const ref = firstNonBlank(j, "referer").replace(/\/+$/, "");
      const headers = ref ? { Referer: `${ref}/` } : {};
      const mapStreams = (arr = []) =>
        arr
          .filter((o) => firstNonBlank(o, "url").startsWith("http"))
          .map((o, i) => {
            const url = firstNonBlank(o, "url");
            const hls = firstNonBlank(o, "type").toLowerCase() === "hls" || url.includes(".m3u8") || url.includes("/m/");
            const q = firstNonBlank(o, "quality") || (hls ? "Auto" : "HD");
            return { id: `s2_${i}`, label: `${q} • Server 2`, quality: q, url, format: hls ? "HLS" : "MP4", headers };
          });

      const streams = mapStreams(j.streams || []);
      const epMap = {};
      const epStreams = {};
      for (const e of j.episodes || []) {
        const se = Math.max(1, Number(e.season || 1));
        const ep = Number(e.episode || 0);
        if (ep <= 0) continue;
        const key = `${se}_${ep}`;
        if (!epMap[se]) epMap[se] = [];
        epMap[se].push({ season: se, episode: ep, title: firstNonBlank(e, "title") || `Episode ${ep}`, path: firstNonBlank(e, "path") });
        const es = mapStreams(e.streams || []);
        if (es.length) epStreams[key] = es;
      }
      const seasons = Object.keys(epMap)
        .map(Number)
        .sort((a, b) => a - b)
        .map((se) => ({ seasonNumber: se, title: `Season ${se}`, episodes: epMap[se].sort((a, b) => a.episode - b.episode) }));

      return {
        item: { ...item, posterUrl: item.posterUrl || firstNonBlank(j, "poster") },
        synopsis: firstNonBlank(j, "synopsis") || item.description,
        durationText: "",
        seasons,
        cast: [],
        dubVersions: [],
        streams,
        epStreams,
        related: []
      };
    }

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
      seasons = rawSeasons.map((s, idx) => {
        const seNum = Number(s.se || s.season || idx + 1);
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
    return { item, synopsis, durationText, seasons, cast, dubVersions, streams: [], related };
  },

  async getStreams(detail, season = 0, episode = 0, { lang = "en" } = {}) {
    const item = detail.item;
    if (item.source === "movielinkbd") {
      const key = `${Math.max(1, season)}_${episode}`;
      if (episode > 0 && detail.epStreams?.[key]?.length) {
        return { streams: detail.epStreams[key], captions: [] };
      }
      if (episode > 0) {
        const seObj = detail.seasons?.find((s) => s.seasonNumber === season);
        const epObj = seObj?.episodes?.find((e) => e.episode === episode);
        if (epObj?.path) {
          const epRes = await callServer2(`/detail?path=${encodeURIComponent(epObj.path)}`);
          if (epRes?.streams?.length) {
            const ref = firstNonBlank(epRes, "referer").replace(/\/+$/, "");
            const headers = ref ? { Referer: `${ref}/` } : {};
            const mapped = epRes.streams.filter((o) => firstNonBlank(o, "url").startsWith("http")).map((o, i) => ({
              id: `s2ep_${i}`,
              label: `${firstNonBlank(o, "quality") || "HD"} • Server 2`,
              quality: firstNonBlank(o, "quality") || "HD",
              url: firstNonBlank(o, "url"),
              format: firstNonBlank(o, "url").includes(".m3u8") ? "HLS" : "MP4",
              headers
            }));
            if (mapped.length) return { streams: mapped, captions: [] };
          }
        }
      }
      return { streams: detail.streams || [], captions: [] };
    }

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

    const p = parseStreamList(res?.play, "Play");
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
