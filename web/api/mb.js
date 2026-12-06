import { onRequest } from "../functions/api/mb.js";

export const config = { runtime: "edge" };

export default async function handler(request) {
  return onRequest({ request });
}
