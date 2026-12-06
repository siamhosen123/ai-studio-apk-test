import { onRequest as handleProxy } from "./functions/api/proxy.js";
import { onRequest as handleMb } from "./functions/api/mb.js";

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    if (url.pathname === "/api/proxy") {
      return handleProxy({ request, env, ctx });
    }
    if (url.pathname === "/api/mb") {
      return handleMb({ request, env, ctx });
    }
    if (env?.ASSETS) {
      return env.ASSETS.fetch(request);
    }
    return new Response("Not Found", { status: 404 });
  }
};
