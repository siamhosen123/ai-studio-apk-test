import { proxiedUrl } from "./api.js";

export const TV_GROUPS = [
  "All", "Bangladesh", "Bangla", "Sports", "News", "Entertainment",
  "Movies", "Kids", "Music", "Documentary", "Devotional", "India", "International"
];

function inferGroup(name) {
  const n = name.toLowerCase();
  const has = (...keys) => keys.some((k) => n.includes(k));
  if (has("kids", "kidz", "cartoon", "pogo", "nick", "duronto", "yay", "cbbc", "cbeebies", "tiny pop", "jimjam", "mr bean", "planet fun") || n === "pop") return "Kids";
  if (has("discovery", "national geographic", "nat geo", "animal planet", "bbc earth", "history", "pbs america", "quest", "foodxp", "travelxp", "master chef")) return "Documentary";
  if (has("sport", "kabaddi", "khel", "dazn", "fifa", "mutv", "hard knocks", "ski tv", "setanta", "gazi", "ptv sports")) return "Sports";
  if (has("iqra", "islam", "eman channel", "takbeer", "noor tv", "deen tv", "ahlulbayt", "madani", "peace tv", "aastha", "bhakti", "sanskar")) return "Devotional";
  if (has("news", "khabar", "samachar", "aaj tak", "ndtv", "times now", "republic", "tv9", "ekhon", "dbc", "somoy", "jamuna", "independent", "ekattor", "channel 24", "cnbc", "wion", "bloomberg", "talktv", "sky news")) return "News";
  if (has("music", "9xm", "mastiii", "beats", "gaane", "mtv", "totalmusic", "afrobeats", "now 80s")) return "Music";
  if (has("movie", "cinema", "cineplex", "flix", "goldmines", "jalsha movies", "talking pictures")) return "Movies";
  return "Entertainment";
}

function inferTags(name, country, group) {
  const tags = new Set([group]);
  if (country === "bd") tags.add("Bangladesh");
  if (country === "in") tags.add("India");
  if (country && country !== "bd" && country !== "in") tags.add("International");
  const n = name.toLowerCase();
  if (country === "bd" || ["bangla", "kolkata", "jalsha", "ananda", "ghanta", "spondon", "aath", "aakaash", "channel s uk"].some((k) => n.includes(k))) {
    tags.add("Bangla");
  }
  return Array.from(tags);
}

export function parseM3U(text) {
  const entries = [];
  let info = null;
  let ua = "";
  let ref = "";

  const attr = (key, line) => {
    const m = line.match(new RegExp(`${key}="([^"]*)"`, "i"));
    return m ? m[1] : "";
  };

  for (const raw of text.split(/\r?\n/)) {
    const line = raw.trim();
    const low = line.toLowerCase();
    if (low.startsWith("#extinf")) {
      info = line;
      ua = "";
      ref = "";
    } else if (low.startsWith("#extvlcopt:http-user-agent=")) {
      ua = line.split("user-agent=").pop().trim();
    } else if (low.startsWith("#extvlcopt:http-referrer=")) {
      ref = line.split("referrer=").pop().trim();
    } else if (low.startsWith("http") && info) {
      if (low.includes(".mpd")) {
        info = null;
        continue; // Browsers play HLS .m3u8 natively/hls.js
      }
      const rawTitle = info.split(",").pop().trim();
      const qMatch = rawTitle.match(/\((\d{3,4}[pi])\)/i);
      const quality = qMatch ? qMatch[1].replace(/i$/i, "p") : "Live";
      const name = rawTitle.replace(/\s*\(\d{3,4}[pi]\)\s*/gi, " ").replace(/\s*\[[^\]]*\]/g, "").trim();
      if (name) {
        entries.push({
          name,
          tvgId: attr("tvg-id", info),
          group: attr("group-title", info),
          logo: attr("tvg-logo", info),
          quality,
          ua,
          referer: ref,
          url: line
        });
      }
      info = null;
      ua = "";
      ref = "";
    }
  }

  const map = new Map();
  for (const e of entries) {
    const k = (e.tvgId || e.name).toLowerCase();
    if (!map.has(k)) map.set(k, []);
    map.get(k).push(e);
  }

  const channels = [];
  for (const [k, list] of map.entries()) {
    list.sort((a, b) => (b.url.startsWith("https") - a.url.startsWith("https")) || ((parseInt(b.quality) || 0) - (parseInt(a.quality) || 0)));
    const seen = new Set();
    const sources = [];
    for (const e of list) {
      if (seen.has(e.url)) continue;
      seen.add(e.url);
      const headers = {};
      if (e.ua) headers["User-Agent"] = e.ua;
      if (e.referer) headers.Referer = e.referer;
      sources.push({ url: e.url, quality: e.quality || "Live", headers });
    }
    const first = list[0];
    const baseId = (first.tvgId || "").split("@")[0];
    const country = baseId.includes(".") ? baseId.split(".").pop().toLowerCase() : "";
    const group = TV_GROUPS.includes(first.group) ? first.group : inferGroup(first.name);
    const tags = inferTags(first.name, country, group);
    channels.push({
      id: `tv_${k.replace(/[^a-z0-9]/g, "_")}`,
      name: first.name,
      group,
      tags,
      tvgId: baseId,
      logo: list.find((x) => x.logo)?.logo || "",
      sources
    });
  }

  return channels.sort((a, b) => {
    const abd = a.tags.includes("Bangladesh") ? 1 : 0;
    const bbd = b.tags.includes("Bangladesh") ? 1 : 0;
    if (abd !== bbd) return bbd - abd;
    const abn = a.tags.includes("Bangla") ? 1 : 0;
    const bbn = b.tags.includes("Bangla") ? 1 : 0;
    if (abn !== bbn) return bbn - abn;
    return a.name.localeCompare(b.name);
  });
}

let cachedChannels = null;
let cachedLogos = null;

export async function loadTvChannels(force = false, extraUrl = "") {
  if (!force && cachedChannels) return cachedChannels;

  const fetchText = async (u) => {
    try {
      const r = await fetch(u);
      return r.ok ? r.text() : "";
    } catch {
      return "";
    }
  };

  const [bd, uk, india, extra] = await Promise.all([
    fetchText("/assets/tv_channels.m3u"),
    fetchText("/assets/tv_more.m3u"),
    fetchText(proxiedUrl("https://iptv-org.github.io/iptv/countries/in.m3u")),
    extraUrl ? fetchText(proxiedUrl(extraUrl)) : Promise.resolve("")
  ]);

  const parsed = parseM3U(`${bd}\n${uk}\n${extra}\n${india}`);
  if (parsed.length) cachedChannels = parsed;
  return parsed;
}

export async function attachTvLogos(channels) {
  if (!cachedLogos) {
    try {
      const r = await fetch("https://iptv-org.github.io/api/logos.json");
      if (r.ok) {
        const arr = await r.json();
        const best = {};
        for (const item of arr) {
          const ch = (item.channel || "").toLowerCase();
          const u = item.url || "";
          if (!ch || !u.startsWith("http")) continue;
          const score = (item.feed ? 0 : 200000) + (u.endsWith(".svg") ? 0 : 100000) + (item.width || 0);
          if (!best[ch] || best[ch].s < score) best[ch] = { s: score, u };
          const base = ch.split(".")[0];
          if (!best[`#${base}`] || best[`#${base}`].s < score) best[`#${base}`] = { s: score, u };
        }
        cachedLogos = Object.fromEntries(Object.entries(best).map(([k, v]) => [k, v.u]));
      }
    } catch {
      cachedLogos = {};
    }
  }
  if (!cachedLogos) return channels;
  return channels.map((ch) => {
    if (ch.logo) return ch;
    const id = (ch.tvgId || "").toLowerCase();
    const logo = cachedLogos[id] || cachedLogos[`#${id.split(".")[0]}`] || "";
    return logo ? { ...ch, logo } : ch;
  });
}
