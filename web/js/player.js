import { proxiedUrl, loadSubtitles } from "./api.js";

let activeHls = null;
let subtitleCues = [];
let onFailureCallback = null;
let onProgressCallback = null;

export function destroyPlayer(videoEl) {
  if (activeHls) {
    activeHls.destroy();
    activeHls = null;
  }
  if (videoEl) {
    videoEl.pause();
    videoEl.removeAttribute("src");
    videoEl.load();
  }
  subtitleCues = [];
}

export async function loadSubtitlesIntoOverlay(url, subtitleEl) {
  if (!url) {
    subtitleCues = [];
    if (subtitleEl) { subtitleEl.textContent = ""; subtitleEl.classList.add("hidden"); }
    return;
  }
  subtitleCues = await loadSubtitles(url);
}

export function attachStreamToVideo({
  videoEl,
  subtitleEl,
  stream,
  startSeconds = 0,
  useProxy = true,
  onReady,
  onError,
  onProgress
}) {
  if (!videoEl || !stream?.url) return;
  destroyPlayer(videoEl);
  onFailureCallback = onError;
  onProgressCallback = onProgress;

  const playbackUrl = useProxy ? proxiedUrl(stream.url, stream.headers || {}) : stream.url;
  const isHls = stream.format === "HLS" || stream.url.includes(".m3u8") || stream.url.includes("/m/");

  let seekDone = false;
  videoEl.onloadedmetadata = () => {
    if (!seekDone && startSeconds > 5 && Number.isFinite(videoEl.duration)) {
      seekDone = true;
      try { videoEl.currentTime = startSeconds; } catch {}
    }
    onReady?.();
  };

  videoEl.ontimeupdate = () => {
    const t = videoEl.currentTime || 0;
    const d = Number.isFinite(videoEl.duration) ? videoEl.duration : 0;
    if (t > 0) onProgressCallback?.(t, d);
    if (subtitleEl) {
      if (subtitleCues.length) {
        const cue = subtitleCues.find((c) => t >= c.start && t <= c.end);
        subtitleEl.textContent = cue ? cue.text : "";
        subtitleEl.classList.toggle("hidden", !cue);
      } else {
        subtitleEl.classList.add("hidden");
      }
    }
  };

  videoEl.onerror = () => {
    if (useProxy) {
      attachStreamToVideo({
        videoEl, subtitleEl, stream, startSeconds, useProxy: false, onReady, onError, onProgress
      });
    } else {
      onFailureCallback?.(stream.url);
    }
  };

  if (isHls && window.Hls && window.Hls.isSupported()) {
    const hls = new window.Hls({
      enableWorker: true,
      lowLatencyMode: true,
      backBufferLength: 30
    });
    activeHls = hls;
    hls.loadSource(playbackUrl);
    hls.attachMedia(videoEl);
    hls.on(window.Hls.Events.MANIFEST_PARSED, () => {
      onReady?.();
      videoEl.play().catch(() => {});
    });
    hls.on(window.Hls.Events.ERROR, (_, data) => {
      if (data?.fatal) {
        if (useProxy) {
          // Retry once direct if proxy isn't running (e.g. static GitHub Pages without external proxy)
          attachStreamToVideo({
            videoEl, subtitleEl, stream, startSeconds, useProxy: false, onReady, onError, onProgress
          });
        } else {
          onFailureCallback?.(stream.url);
        }
      }
    });
  } else {
    videoEl.src = playbackUrl;
    videoEl.play().catch(() => {});
  }
}
