// FemboyClub quota proxy.
// Sits in front of the Stoat file server (autumn) and enforces a per-user
// daily upload budget. Per-file limit and the total bucket quota are enforced
// by autumn config / MinIO; this only counts bytes per user per day.
//
// No dependencies: Node 18+ (global fetch).

const http = require("node:http");
const fs = require("node:fs");
const path = require("node:path");

const PORT = Number(process.env.PORT || 14707);
const AUTUMN_URL = new URL(process.env.AUTUMN_URL || "http://autumn:14704");
const API_URL = new URL(process.env.API_URL || "http://api:14702");
const DAILY_LIMIT = Number(process.env.DAILY_LIMIT || 524_288_000); // 500 MB
const STATE_FILE = process.env.STATE_FILE || "/data/quota-state.json";
const USER_CACHE_MS = 10 * 60 * 1000;

/** dayKey -> { userId -> bytes } */
let state = {};
/** token -> { userId, at } */
const userCache = new Map();

function dayKey(d = new Date()) {
  return d.toISOString().slice(0, 10);
}

function loadState() {
  try {
    state = JSON.parse(fs.readFileSync(STATE_FILE, "utf8")) || {};
  } catch {
    state = {};
  }
  // keep only the last 3 days
  const keep = new Set([dayKey(), dayKey(new Date(Date.now() - 86400000))]);
  for (const k of Object.keys(state)) if (!keep.has(k)) delete state[k];
}

let saveTimer = null;
function saveStateSoon() {
  if (saveTimer) return;
  saveTimer = setTimeout(() => {
    saveTimer = null;
    try {
      fs.mkdirSync(path.dirname(STATE_FILE), { recursive: true });
      fs.writeFileSync(STATE_FILE, JSON.stringify(state));
    } catch (e) {
      console.error("state save failed:", e.message);
    }
  }, 2000);
}

function usedToday(userId) {
  return (state[dayKey()] && state[dayKey()][userId]) || 0;
}

function charge(userId, bytes) {
  const d = dayKey();
  state[d] = state[d] || {};
  state[d][userId] = (state[d][userId] || 0) + bytes;
  saveStateSoon();
}

async function resolveUser(authorization) {
  if (!authorization) return null;
  const cached = userCache.get(authorization);
  if (cached && Date.now() - cached.at < USER_CACHE_MS) return cached.userId;

  try {
    const res = await fetch(new URL("/users/@me", API_URL), {
      headers: { Authorization: authorization },
    });
    if (!res.ok) return null;
    const user = await res.json();
    const userId = user && (user._id || user.id);
    if (!userId) return null;
    userCache.set(authorization, { userId, at: Date.now() });
    return userId;
  } catch (e) {
    console.error("user lookup failed:", e.message);
    return null;
  }
}

function quotaError(res, max) {
  const body = JSON.stringify({ type: "FileTooLarge", max });
  res.writeHead(413, {
    "content-type": "application/json",
    "content-length": Buffer.byteLength(body),
  });
  res.end(body);
}

const server = http.createServer(async (req, res) => {
  const isUpload = req.method === "POST" && !req.url.startsWith("/fetch");

  if (isUpload) {
    // Multipart overhead is tiny (<1 KB); counting the whole request body
    // slightly over-estimates, which is the safe direction for a quota.
    const raw = req.headers["content-length"];
    const size = raw ? Math.max(0, Number(raw)) : 0;

    if (size > 0) {
      const userId = await resolveUser(req.headers["authorization"]);
      if (userId && usedToday(userId) + size > DAILY_LIMIT) {
        // drain the request so the client gets a clean response
        req.resume();
        return quotaError(res, DAILY_LIMIT);
      }
      req.fcUser = userId;
      req.fcSize = size;
    }
  }

  const target = new URL(req.url.replace(/^\//, ""), AUTUMN_URL);
  const headers = { ...req.headers, host: target.host };

  const upstream = http.request(
    target,
    { method: req.method, headers },
    (up) => {
      res.writeHead(up.statusCode || 502, up.headers);
      up.pipe(res);
      up.on("end", () => {
        if (isUpload && up.statusCode === 200 && req.fcUser && req.fcSize) {
          charge(req.fcUser, req.fcSize);
        }
      });
    },
  );

  upstream.on("error", (err) => {
    console.error("upstream error:", err.message);
    if (!res.headersSent) {
      res.writeHead(502, { "content-type": "application/json" });
      res.end(JSON.stringify({ type: "InternalError" }));
    }
  });

  req.pipe(upstream);
});

loadState();
server.listen(PORT, "0.0.0.0", () => {
  console.log(`quota proxy listening on :${PORT}, daily limit ${DAILY_LIMIT} bytes`);
});

process.on("SIGTERM", () => {
  try {
    fs.mkdirSync(path.dirname(STATE_FILE), { recursive: true });
    fs.writeFileSync(STATE_FILE, JSON.stringify(state));
  } catch {}
  process.exit(0);
});