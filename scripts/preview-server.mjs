// Local UI preview: serves the built web client with a mock API so the auth
// screen can be inspected without the real stack.
// Usage: node scripts\preview-server.mjs [port]
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const DIST = path.join(ROOT, "web", "packages", "client", "dist");
const PORT = Number(process.argv[2] || process.env.PORT || 8100);

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json",
  ".webmanifest": "application/manifest+json",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".ico": "image/x-icon",
  ".ogg": "audio/ogg",
  ".woff": "font/woff",
  ".woff2": "font/woff2",
  ".ttf": "font/ttf",
  ".map": "application/json",
  ".txt": "text/plain; charset=utf-8",
};

function send(res, code, type, body) {
  res.writeHead(code, { "content-type": type, "access-control-allow-origin": "*" });
  res.end(body);
}

const limits = {
  outgoing_friend_requests: 10,
  bots: 5,
  message_length: 2000,
  message_attachments: 5,
  servers: 100,
  voice_quality: 16000,
  video: true,
  video_resolution: [1920, 1080],
  video_aspect_ratio: [0.3, 10],
  file_upload_size_limits: {
    attachments: 104857600,
    avatars: 10485760,
    backgrounds: 10485760,
    icons: 5242880,
    banners: 10485760,
    emojis: 1048576,
  },
};

const config = {
  stoat: "0.16.0",
  revolt: "0.16.0",
  features: {
    captcha: { enabled: false, key: "" },
    email: false,
    invite_only: true,
    autumn: { enabled: true, url: `http://127.0.0.1:${PORT}/autumn` },
    january: { enabled: true, url: `http://127.0.0.1:${PORT}/january` },
    livekit: {
      enabled: true,
      nodes: [{ name: "worldwide", lat: 0, lon: 0, public_url: `ws://127.0.0.1:${PORT}/livekit` }],
    },
    limits: {
      global: {
        group_size: 100,
        message_embeds: 5,
        message_replies: 5,
        message_reactions: 20,
        server_emoji: 100,
        server_roles: 200,
        server_channels: 200,
        body_limit_size: 130000000,
        restrict_server_creation: [],
        new_user_hours: 72,
        max_invite_duration_days: 30,
      },
      new_user: limits,
      default: limits,
    },
    legal_links: { terms_of_service: "", privacy_policy: "", guidelines: "" },
    assets: `http://127.0.0.1:${PORT}/stoat-assets`,
  },
  ws: `ws://127.0.0.1:${PORT}/ws`,
  app: `http://127.0.0.1:${PORT}`,
  vapid: "",
};

const server = http.createServer((req, res) => {
  const url = new URL(req.url, `http://127.0.0.1:${PORT}`);

  if (url.pathname === "/.well-known/stoat") {
    return send(
      res,
      200,
      "application/json",
      JSON.stringify({ api: `http://127.0.0.1:${PORT}/api` }),
    );
  }

  if (url.pathname === "/api" || url.pathname === "/api/") {
    return send(res, 200, "application/json", JSON.stringify(config));
  }

  if (url.pathname.startsWith("/api/")) {
    // Enough for the shell to render; real calls will fail gracefully.
    return send(res, 404, "application/json", JSON.stringify({ type: "NotFound" }));
  }

  let file = path.join(DIST, decodeURIComponent(url.pathname));
  if (url.pathname === "/" || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
    file = path.join(DIST, "index.html");
  }

  try {
    const data = fs.readFileSync(file);
    const ext = path.extname(file).toLowerCase();
    send(res, 200, MIME[ext] || "application/octet-stream", data);
  } catch (e) {
    send(res, 404, "text/plain", "not found");
  }
});

server.listen(PORT, "127.0.0.1", () => {
  console.log(`preview: http://127.0.0.1:${PORT}  (dist: ${DIST})`);
});