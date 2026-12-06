const PRIMARY_HOSTS = [
  "https://h5-api.aoneroom.com",
  "https://moviebox01.com",
  "https://movie-box.co",
  "https://themoviebox.xyz"
];
const SPORTS_HOST = "https://h5-sport-api.aoneroom.com";
const CHROME_UA =
  "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";

let preferredHostIdx = 0;
let cachedBearer = { token: "", expiresAt: 0 };

function corsJson(data, status = 200, cacheSec = 0) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type",
      "Cache-Control": cacheSec > 0 ? `public, max-age=${cacheSec}, stale-while-revalidate=${cacheSec * 2}` : "no-store"
    }
  });
}

// Pure JS MD5 (RFC 1321) for Edge compatibility
function md5Bytes(inputBytes) {
  const K = new Uint32Array([
    0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee, 0xf57c0faf, 0x4787c62a, 0xa8304613, 0xfd469501,
    0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be, 0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821,
    0xf61e2562, 0xc040b340, 0x265e5a51, 0xe9b6c7aa, 0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
    0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed, 0xa9e3e905, 0xfcefa3f8, 0x676f02d9, 0x8d2a4c8a,
    0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c, 0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70,
    0x289b7ec6, 0xeaa127fa, 0xd4ef3085, 0x04881d05, 0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
    0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039, 0x655b59c3, 0x8f0ccc92, 0xffeff47d, 0x85845dd1,
    0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1, 0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391
  ]);
  const S = [
    7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
    5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
    4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
    6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21
  ];
  const origLen = inputBytes.length;
  const padLen = ((origLen + 8) >> 6) * 64 + 64;
  const buf = new Uint8Array(padLen);
  buf.set(inputBytes);
  buf[origLen] = 0x80;
  const bitLen = origLen * 8;
  const dv = new DataView(buf.buffer);
  dv.setUint32(padLen - 8, bitLen >>> 0, true);
  dv.setUint32(padLen - 4, Math.floor(bitLen / 4294967296), true);

  let a0 = 0x67452301, b0 = 0xefcdab89, c0 = 0x98badcfe, d0 = 0x10325476;
  for (let i = 0; i < padLen; i += 64) {
    let a = a0, b = b0, c = c0, d = d0;
    for (let j = 0; j < 64; j++) {
      let f, g;
      if (j < 16) { f = (b & c) | (~b & d); g = j; }
      else if (j < 32) { f = (d & b) | (~d & c); g = (5 * j + 1) % 16; }
      else if (j < 48) { f = b ^ c ^ d; g = (3 * j + 5) % 16; }
      else { f = c ^ (b | ~d); g = (7 * j) % 16; }
      const word = dv.getUint32(i + g * 4, true);
      const temp = (a + f + K[j] + word) >>> 0;
      const s = S[j];
      const rot = ((temp << s) | (temp >>> (32 - s))) >>> 0;
      a = d; d = c; c = b; b = (b + rot) >>> 0;
    }
    a0 = (a0 + a) >>> 0; b0 = (b0 + b) >>> 0; c0 = (c0 + c) >>> 0; d0 = (d0 + d) >>> 0;
  }
  const out = new Uint8Array(16);
  const ov = new DataView(out.buffer);
  ov.setUint32(0, a0, true); ov.setUint32(4, b0, true); ov.setUint32(8, c0, true); ov.setUint32(12, d0, true);
  return out;
}

function md5Hex(str) {
  const bytes = md5Bytes(new TextEncoder().encode(str));
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

function hmacMd5Base64(keyBytes, message) {
  const block = 64;
  const k = keyBytes.length > block ? md5Bytes(keyBytes) : keyBytes;
  const ipad = new Uint8Array(block).fill(0x36);
  const opad = new Uint8Array(block).fill(0x5c);
  for (let i = 0; i < k.length; i++) {
    ipad[i] ^= k[i];
    opad[i] ^= k[i];
  }
  const msgBytes = new TextEncoder().encode(message);
  const innerInput = new Uint8Array(block + msgBytes.length);
  innerInput.set(ipad); innerInput.set(msgBytes, block);
  const innerHash = md5Bytes(innerInput);
  const outerInput = new Uint8Array(block + 16);
  outerInput.set(opad); outerInput.set(innerHash, block);
  const digest = md5Bytes(outerInput);
  let bin = "";
  for (const b of digest) bin += String.fromCharCode(b);
  return btoa(bin);
}

function clientToken(tsSec = Math.floor(Date.now() / 1000)) {
  const rev = String(tsSec).split("").reverse().join("");
  return `${tsSec},${md5Hex(rev)}`;
}

function fetchWithTimeout(url, opts = {}, ms = 4500) {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), ms);
  return fetch(url, { ...opts, signal: ctrl.signal }).finally(() => clearTimeout(timer));
}

function orderedHosts() {
  const out = [];
  for (let i = 0; i < PRIMARY_HOSTS.length; i++) {
    const idx = (preferredHostIdx + i) % PRIMARY_HOSTS.length;
    out.push([idx, PRIMARY_HOSTS[idx]]);
  }
  return out;
}

async function bootstrapBearer(lang) {
  if (cachedBearer.token && Date.now() < cachedBearer.expiresAt) {
    return cachedBearer.token;
  }
  for (const [idx, host] of orderedHosts()) {
    try {
      const r = await fetchWithTimeout(`${host}/wefeed-h5api-bff/subject/everyone-search`, {
        headers: {
          "User-Agent": CHROME_UA,
          Accept: "application/json",
          Referer: "https://movie-box.co/",
          "X-Client-Info": '{"timezone":"Asia/Dhaka"}',
          "X-Vip-Restrict": "0",
          "X-No-High-Risk-Restrict": "1",
          "X-Request-Lang": lang || "en",
          "X-Client-Token": clientToken(),
          "X-Forwarded-For": "103.106.238.10",
          "X-Real-IP": "103.106.238.10"
        }
      }, 3500);
      const xUser = r.headers.get("x-user");
      if (xUser) {
        const j = JSON.parse(xUser);
        if (j?.token) {
          preferredHostIdx = idx;
          cachedBearer = { token: j.token, expiresAt: Date.now() + 300000 };
          return j.token;
        }
      }
      const cookie = r.headers.get("set-cookie") || "";
      const m = cookie.match(/token=([^;]+)/);
      if (m && m[1]) {
        preferredHostIdx = idx;
        cachedBearer = { token: m[1], expiresAt: Date.now() + 300000 };
        return m[1];
      }
    } catch {}
  }
  return "";
}

async function callMovieBox({ path, query = {}, method = "GET", body = null, lang = "en", referer = "https://movie-box.co/", sports = false, requireBearer = false, timeoutMs = 4500 }) {
  let bearer = requireBearer && !sports ? await bootstrapBearer(lang) : "";
  const hosts = sports ? [[0, SPORTS_HOST]] : orderedHosts();

  for (const [idx, host] of hosts) {
    try {
      const url = new URL(host + path);
      for (const [k, v] of Object.entries(query)) {
        if (v !== undefined && v !== null && String(v) !== "") url.searchParams.set(k, String(v));
      }
      let origin = "https://moviebox01.com";
      try { const ru = new URL(referer); origin = `${ru.protocol}//${ru.host}`; } catch {}

      const headers = {
        "User-Agent": CHROME_UA,
        Accept: "application/json",
        Referer: referer,
        Origin: origin,
        "X-Client-Info": '{"timezone":"Asia/Dhaka"}',
        "X-Vip-Restrict": "0",
        "X-No-High-Risk-Restrict": "1",
        "X-Request-Lang": lang || "en",
        "X-Forwarded-For": "103.106.238.10",
        "X-Real-IP": "103.106.238.10"
      };
      if (!sports && bearer) headers.Authorization = `Bearer ${bearer}`;
      else headers["X-Client-Token"] = clientToken();
      if (method === "POST") headers["Content-Type"] = "application/json; charset=utf-8";

      const res = await fetchWithTimeout(url.toString(), {
        method,
        headers,
        body: method === "POST" ? JSON.stringify(body || {}) : undefined
      }, timeoutMs);
      if (!res.ok) {
        if (res.status === 401 && requireBearer) {
          cachedBearer = { token: "", expiresAt: 0 };
          bearer = await bootstrapBearer(lang);
        }
        continue;
      }
      const json = await res.json();
      if (json && (json.code === 0 || json.data !== undefined)) {
        if (!sports) preferredHostIdx = idx;
        return json;
      }
    } catch {}
  }
  return null;
}

async function callNativeMobileSubject(subjectId) {
  try {
    const ts = Date.now();
    const canonical = `GET\napplication/json\napplication/json\n\n${ts}\n\n/wefeed-mobile-bff/subject-api/get?subjectId=${subjectId}`;
    const innerB64 = atob("NzZpUmwwN3MweFNOOWpxbUVXQXQ3OUVCSlp1bElRSXNWNjRGWnIyTw==");
    const rawKey = atob(innerB64);
    const keyBytes = Uint8Array.from(rawKey, (c) => c.charCodeAt(0));
    const sig = `${ts}|2|${hmacMd5Base64(keyBytes, canonical)}`;
    const revDigest = md5Hex(String(ts).split("").reverse().join(""));
    const bootstrapToken =
      "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ1aWQiOjM0NjAxNDA0MzgyNjk3MTY4NjQsImV4cCI6MTgwMTk3ODU1NywiaWF0IjoxNzk0MjAyMjU3fQ.tSv09S1MYBgQe4NnlsRzk7OrYoHG5KZqL9nAIrvxag0";

    const res = await fetchWithTimeout(`https://api3.aoneroom.com/wefeed-mobile-bff/subject-api/get?subjectId=${encodeURIComponent(subjectId)}`, {
      headers: {
        "user-agent": "com.community.mbox.in/50020130 (Linux; U; Android 14; en_IN; Pixel 8; Build/UD1A.230803.041; Cronet/145.0.7582.0)",
        accept: "application/json",
        "content-type": "application/json",
        "x-client-token": `${ts},${revDigest}`,
        "x-tr-signature": sig,
        "x-client-info": '{"package_name":"com.community.mbox.in","version_name":"4.0.03.0920.03","version_code":50020130,"os":"android","os_version":"14","device_id":"cyntria00112233445566778899aabbcc","install_store":"official","brand":"Google","model":"Pixel 8","system_language":"en","net":"NETWORK_WIFI","region":"IN","timezone":"Asia/Calcutta"}',
        "x-client-status": "0",
        authorization: `Bearer ${bootstrapToken}`
      }
    }, 3500);
    if (!res.ok) return null;
    const json = await res.json();
    return json?.data || null;
  } catch {
    return null;
  }
}

export async function onRequest(context) {
  const { request } = context;
  if (request.method === "OPTIONS") return corsJson({}, 204);

  const reqUrl = new URL(request.url);
  const action = reqUrl.searchParams.get("action") || "ping";
  const lang = reqUrl.searchParams.get("lang") || "en";

  if (action === "ping") {
    const start = Date.now();
    const res = await callMovieBox({ path: "/wefeed-h5api-bff/subject/everyone-search", lang, timeoutMs: 3500 });
    return corsJson({ online: Boolean(res), latencyMs: Date.now() - start });
  }

  if (action === "home") {
    const [home, sports, upcoming, trending, ranking] = await Promise.all([
      callMovieBox({ path: "/wefeed-h5api-bff/home", query: { host: "movie-box.co" }, lang, timeoutMs: 5000 }),
      callMovieBox({ path: "/wefeed-h5api-bff/live/match-list-v5", sports: true, timeoutMs: 2800 }),
      callMovieBox({ path: "/wefeed-h5api-bff/upcoming-subject-list", query: { page: "1", perPage: "24" }, lang, timeoutMs: 3000 }),
      callMovieBox({ path: "/wefeed-h5api-bff/subject/trending", query: { page: "1", perPage: "28" }, lang, timeoutMs: 3500 }),
      callMovieBox({ path: "/wefeed-h5api-bff/ranking-list/content", query: { id: "872031290915189720", page: "1", perPage: "20" }, lang, timeoutMs: 3000 })
    ]);
    return corsJson({ home, sports, upcoming, trending, ranking }, 200, 120);
  }

  if (action === "upcoming") {
    const page = reqUrl.searchParams.get("page") || "1";
    return corsJson(await callMovieBox({ path: "/wefeed-h5api-bff/upcoming-subject-list", query: { page, perPage: "24" }, lang }) || {}, 200, 120);
  }

  if (action === "reels") {
    const page = reqUrl.searchParams.get("page") || "1";
    const [t, u] = await Promise.all([
      callMovieBox({ path: "/wefeed-h5api-bff/subject/trending", query: { page, perPage: "24" }, lang, timeoutMs: 4000 }),
      callMovieBox({ path: "/wefeed-h5api-bff/upcoming-subject-list", query: { page, perPage: "20" }, lang, timeoutMs: 3500 })
    ]);
    return corsJson({ trending: t, upcoming: u }, 200, 120);
  }

  if (action === "hotSearch") {
    return corsJson(await callMovieBox({ path: "/wefeed-h5api-bff/subject/everyone-search", lang }) || {}, 200, 300);
  }

  if (action === "filterOptions") {
    return corsJson(await callMovieBox({ path: "/wefeed-h5api-bff/filter", lang }) || {}, 200, 600);
  }

  if (action === "suggest") {
    const q = reqUrl.searchParams.get("q") || "";
    return corsJson(await callMovieBox({ path: "/wefeed-h5api-bff/subject/search-suggest", method: "POST", body: { keyword: q, perPage: 10 }, lang, timeoutMs: 3000 }) || {});
  }

  if (action === "search") {
    const q = reqUrl.searchParams.get("q") || "";
    const page = Number(reqUrl.searchParams.get("page") || "1");
    return corsJson(
      await callMovieBox({
        path: "/wefeed-h5api-bff/subject/search",
        method: "POST",
        body: { keyword: q, page, perPage: 24, subjectType: 0 },
        lang,
        requireBearer: true
      }) || {},
      200,
      60
    );
  }

  if (action === "filter") {
    const category = (reqUrl.searchParams.get("category") || "movies").toLowerCase();
    const genre = reqUrl.searchParams.get("genre") || "";
    const year = reqUrl.searchParams.get("year") || "";
    const country = reqUrl.searchParams.get("country") || "";
    const page = Number(reqUrl.searchParams.get("page") || "1");
    let channelId = 1;
    if (["tv", "series", "drama", "dramas"].includes(category)) channelId = 2;
    else if (category === "anime") channelId = 6;
    else if (["short", "shorts"].includes(category)) channelId = 7;
    const body = { channelId, page, perPage: 24, sort: "ForYou" };
    if (genre && genre.toLowerCase() !== "all") body.genre = genre;
    if (year && year.toLowerCase() !== "all") body.year = year;
    if (country && country.toLowerCase() !== "all") body.country = country;
    return corsJson(await callMovieBox({ path: "/wefeed-h5api-bff/subject/filter", method: "POST", body, lang }) || {}, 200, 120);
  }

  if (action === "platform") {
    const platform = reqUrl.searchParams.get("platform") || "Netflix";
    const page = reqUrl.searchParams.get("page") || "1";
    // Upstream MovieBox strict max: perPage=6 (higher returns HTTP 400)
    return corsJson(await callMovieBox({ path: "/wefeed-h5api-bff/platform/play-list", query: { page, perPage: "6", platform }, lang }) || {}, 200, 180);
  }

  if (action === "detail") {
    const subjectId = reqUrl.searchParams.get("subjectId") || "";
    const detailPath = (reqUrl.searchParams.get("detailPath") || "movie").replace(/^\/+|\/+$/g, "") || "movie";
    const referer = subjectId ? `https://movie-box.co/movies/${detailPath}?id=${subjectId}` : "https://movie-box.co/";
    const [detail, related, native] = await Promise.all([
      callMovieBox({ path: "/wefeed-h5api-bff/detail", query: { detailPath, subjectId }, lang, referer, timeoutMs: 4500 }),
      subjectId ? callMovieBox({ path: "/wefeed-h5api-bff/subject/detail-rec", query: { subjectId, page: "1", perPage: "18" }, lang, timeoutMs: 3200 }) : null,
      /^\d+$/.test(subjectId) ? callNativeMobileSubject(subjectId) : null
    ]);
    return corsJson({ detail, related, native }, 200, 180);
  }

  if (action === "streams") {
    const subjectId = reqUrl.searchParams.get("subjectId") || "";
    const detailPath = (reqUrl.searchParams.get("detailPath") || "movie").replace(/^\/+|\/+$/g, "") || "movie";
    const se = reqUrl.searchParams.get("se") || "0";
    const ep = reqUrl.searchParams.get("ep") || "0";
    const referer = subjectId ? `https://movie-box.co/movies/${detailPath}?id=${subjectId}` : "https://movie-box.co/";
    const query = { subjectId, se, ep, detailPath, streamSignType: "1" };
    const [play, download] = await Promise.all([
      callMovieBox({ path: "/wefeed-h5api-bff/subject/play", query, lang, referer, timeoutMs: 4500 }),
      callMovieBox({ path: "/wefeed-h5api-bff/subject/download", query, lang, referer, timeoutMs: 4500 })
    ]);
    return corsJson({ play, download });
  }

  if (action === "staff") {
    const staffId = reqUrl.searchParams.get("staffId") || "";
    const [info, works] = await Promise.all([
      callMovieBox({ path: "/wefeed-h5api-bff/staff/staff-related", query: { staffId }, lang }),
      callMovieBox({ path: "/wefeed-h5api-bff/staff/subject-list", query: { perPage: "24", page: "1", staffId }, lang })
    ]);
    return corsJson({ info, works }, 200, 300);
  }

  return corsJson({ error: "Unknown action" }, 400);
}
