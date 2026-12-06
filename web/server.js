import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { onRequest as handleProxy } from "./functions/api/proxy.js";
import { onRequest as handleMb } from "./functions/api/mb.js";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PORT = Number(process.env.PORT || 3000);

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".webmanifest": "application/manifest+json; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".m3u": "text/plain; charset=utf-8",
  ".ico": "image/x-icon"
};

async function sendWebResponse(webRes, nodeRes) {
  nodeRes.statusCode = webRes.status;
  webRes.headers.forEach((val, key) => {
    if (key.toLowerCase() !== "transfer-encoding") {
      nodeRes.setHeader(key, val);
    }
  });
  if (!webRes.body) {
    nodeRes.end();
    return;
  }
  const reader = webRes.body.getReader();
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    nodeRes.write(Buffer.from(value));
  }
  nodeRes.end();
}

const server = http.createServer(async (req, res) => {
  try {
    const host = req.headers.host || `localhost:${PORT}`;
    const proto = req.headers["x-forwarded-proto"] || "http";
    const fullUrl = `${proto}://${host}${req.url || "/"}`;
    const u = new URL(fullUrl);

    if (u.pathname === "/api/proxy") {
      const webReq = new Request(fullUrl, {
        method: req.method,
        headers: req.headers
      });
      const webRes = await handleProxy({ request: webReq });
      await sendWebResponse(webRes, res);
      return;
    }

    if (u.pathname === "/api/mb") {
      const webReq = new Request(fullUrl, {
        method: req.method,
        headers: req.headers
      });
      const webRes = await handleMb({ request: webReq });
      await sendWebResponse(webRes, res);
      return;
    }

    let relPath = decodeURIComponent(u.pathname);
    if (relPath === "/") relPath = "/index.html";
    const safePath = path.normalize(relPath).replace(/^(\.\.[/\\])+/, "");
    let filePath = path.join(__dirname, safePath);

    if (!fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
      filePath = path.join(__dirname, "index.html");
    }

    const ext = path.extname(filePath).toLowerCase();
    res.setHeader("Content-Type", MIME[ext] || "application/octet-stream");
    fs.createReadStream(filePath).pipe(res);
  } catch (err) {
    res.statusCode = 500;
    res.end(err?.message || "Internal Server Error");
  }
});

server.listen(PORT, () => {
  console.log(`Cyntria Web running on http://localhost:${PORT}`);
});
