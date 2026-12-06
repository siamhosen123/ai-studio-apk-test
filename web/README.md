# Cyntria Web App (PWA + Anti-Block Stream Proxy)

Complete website version of the Cyntria Android app (`com.cyntria.stream`), built with zero external build steps and an integrated anti-block edge proxy (`/api/mb` & `/api/proxy`) so videos, HLS `.m3u8` playlists, Live TV streams, and API calls work reliably in browsers without CORS or Referer blocks.

## Why Videos Don't Get Blocked Here
Browsers block direct third-party streams because of missing CORS headers or `Referer`/`User-Agent` checks. Cyntria Web ships with serverless/edge proxy adapters for all major free hosts:
- `functions/api/mb.js` & `functions/api/proxy.js` -> **Cloudflare Pages** (Edge, free unlimited requests)
- `api/mb.js` & `api/proxy.js` -> **Vercel**
- `server.js` -> **Render / Railway / VPS / Local Node.js** (zero npm dependencies, Node 18+)

The proxy automatically forwards `Range` headers (for instant video seeking), injects required upstream `Referer` / `User-Agent`, rewrites `.m3u8` segments through `/api/proxy`, and enforces SSRF protection.

---

## Option 1: Host Free on Cloudflare Pages (Recommended)
1. Push this repo to GitHub.
2. Go to **Cloudflare Dashboard -> Workers & Pages -> Create -> Pages -> Connect to Git**.
3. Select your repository and configure:
   - **Build command**: *(leave empty)*
   - **Build output directory**: `web`
4. Click **Save and Deploy**.
5. Done! Both your website (`https://your-app.pages.dev`) and `/api/mb` + `/api/proxy` Edge Functions work automatically with zero configuration.

## Option 2: Host Free on Vercel
1. Go to **Vercel -> Add New Project -> Import Git Repo**.
2. Set **Root Directory** to `web`.
3. Click **Deploy** (`web/vercel.json` and `web/api/*.js` handle routing automatically).

## Option 3: Host on Render / Railway / Localhost (Node 18+)
Run directly with Node.js (no `npm install` required):
```bash
cd web
node server.js
```
On Render, set **Root Directory** to `web` and **Start Command** to `node server.js`.

---

## Install as an App on iPhone & Android (No IPA / No Apple Certificate Needed)
- **iPhone / iPad (Safari)**: Open your deployed website -> tap **Share** -> **Add to Home Screen**.
- **Android (Chrome)**: Tap **Install App** inside **Profile & Settings** or Chrome menu -> **Install App**.
