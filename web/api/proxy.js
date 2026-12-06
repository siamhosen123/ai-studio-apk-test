import { onRequest } from "../functions/api/proxy.js";

export const config = { runtime: "edge" };

export default async function handler(request) {
  return onRequest({ request });
}
