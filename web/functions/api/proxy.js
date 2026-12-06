const BLOCKED_HOST_RE = /^(localhost|127\.|10\.|192\.168\.|169\.254\.|0\.0\.0\.0|\[::1\]|172\.(1[6-9]|2\d|3[01])\.)/i;

function isAllowedUrl(raw) {
  try {
    const u = new URL(raw);
    if (u.protocol !== "http:" && u.protocol !== "https:") return null;
    if (BLOCKED_HOST_RE.test(u.hostname)) return null;
    return u;
  } catch {
    return null;
  }
}

function corsHeaders(extra = {}) {
  return {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "GET, HEAD, OPTIONS",
    "Access-Control-Allow-Headers": "Range, Content-Type, Accept",
    "Access-Control-Expose-Headers": "Content-Length, Content-Range, Accept-Ranges, Content-Type",
    ...extra
  };
}

function rewriteM3u8(body, baseUrl, proxyEndpoint, ref, ua) {
  const makeProxyUrl = (target) => {
    try {
      const abs = new URL(target.trim(), baseUrl).toString();
      const p = new URLSearchParams({ url: abs });
      if (ref) p.set("ref", ref);
      if (ua) p.set("ua", ua);
      return `${proxyEndpoint}?${p.toString()}`;
    } catch {
      return target;
    }
  };

  return body
    .split(/\r?\n/)
    .map((line) => {
      const trimmed = line.trim();
      if (!trimmed) return line;
      if (trimmed.startsWith("#")) {
        return line.replace(/URI="([^"]+)"/gi, (_, uri) => `URI="${makeProxyUrl(uri)}"`);
      }
      return makeProxyUrl(trimmed);
    })
    .join("\n");
}

export async function onRequest(context) {
  const { request } = context;
  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders() });
  }

  const reqUrl = new URL(request.url);
  const targetRaw = reqUrl.searchParams.get("url") || "";
  const parsed = isAllowedUrl(targetRaw);
  if (!parsed) {
    return new Response(JSON.stringify({ error: "Invalid or blocked target URL" }), {
      status: 400,
      headers: corsHeaders({ "Content-Type": "application/json" })
    });
  }

  const hostLower = parsed.hostname.toLowerCase();
  const isMbCdn = hostLower.includes("aoneroom.com") || hostLower.includes("hakunaymatata.com") || hostLower.includes("moviebox");
  const ref = reqUrl.searchParams.get("ref") || (isMbCdn ? "https://movie-box.co/" : "");
  const ua =
    reqUrl.searchParams.get("ua") ||
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";
  const dl = reqUrl.searchParams.get("dl") === "1";
  const dlName = (reqUrl.searchParams.get("name") || "cyntria-video.mp4").replace(/[^a-zA-Z0-9._-]/g, "_");

  const headers = new Headers();
  headers.set("User-Agent", ua);
  headers.set("Accept", "*/*");
  headers.set("Accept-Language", "en-US,en;q=0.9");
  if (ref) {
    headers.set("Referer", ref);
    try {
      const rUrl = new URL(ref);
      headers.set("Origin", `${rUrl.protocol}//${rUrl.host}`);
    } catch {}
  }
  const range = request.headers.get("Range");
  if (range) headers.set("Range", range);

  try {
    const upstream = await fetch(parsed.toString(), {
      method: request.method === "HEAD" ? "HEAD" : "GET",
      headers,
      redirect: "follow"
    });

    const ct = (upstream.headers.get("content-type") || "").toLowerCase();
    const finalUrl = upstream.url || parsed.toString();
    const isPlaylist =
      ct.includes("mpegurl") ||
      ct.includes("x-mpegurl") ||
      finalUrl.toLowerCase().includes(".m3u8") ||
      parsed.pathname.toLowerCase().endsWith(".m3u8");

    if (isPlaylist && upstream.ok) {
      const text = await upstream.text();
      if (text.trimStart().startsWith("#EXTM3U")) {
        const rewritten = rewriteM3u8(text, finalUrl, "/api/proxy", ref, ua);
        return new Response(rewritten, {
          status: upstream.status,
          headers: corsHeaders({
            "Content-Type": "application/vnd.apple.mpegurl; charset=utf-8",
            "Cache-Control": "no-store"
          })
        });
      }
      return new Response(text, {
        status: upstream.status,
        headers: corsHeaders({ "Content-Type": ct || "text/plain" })
      });
    }

    const outHeaders = new Headers(corsHeaders());
    for (const h of ["content-type", "content-length", "content-range", "accept-ranges"]) {
      const val = upstream.headers.get(h);
      if (val) outHeaders.set(h, val);
    }
    const isImage = ct.startsWith("image/") || /\.(jpg|jpeg|png|webp|avif|gif|svg)(\?|$)/i.test(parsed.pathname);
    if (isImage && upstream.ok) {
      outHeaders.set("Cache-Control", "public, max-age=604800, stale-while-revalidate=86400");
    } else {
      const cc = upstream.headers.get("cache-control");
      if (cc) outHeaders.set("Cache-Control", cc);
    }
    if (!outHeaders.has("content-type")) {
      outHeaders.set("content-type", isImage ? "image/jpeg" : "application/octet-stream");
    }
    if (dl) {
      outHeaders.set("Content-Disposition", `attachment; filename="${dlName}"`);
    }

    return new Response(upstream.body, {
      status: upstream.status,
      headers: outHeaders
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: err?.message || "Upstream fetch failed" }), {
      status: 502,
      headers: corsHeaders({ "Content-Type": "application/json" })
    });
  }
}
