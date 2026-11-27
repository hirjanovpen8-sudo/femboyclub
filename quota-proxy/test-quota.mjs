// Functional test for the quota proxy (no Docker needed).
// Boots a mock API + mock file server, starts the proxy, checks the daily limit.
import http from "node:http";
import { spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const API_PORT = 14792;
const AUTUMN_PORT = 14794;
const PROXY_PORT = 14797;
const LIMIT = 1000; // bytes, small on purpose
const STATE = path.join(os.tmpdir(), `fc-quota-test-${Date.now()}.json`);

const api = http.createServer((req, res) => {
  if (req.url === "/users/@me") {
    res.writeHead(200, { "content-type": "application/json" });
    return res.end(JSON.stringify({ _id: "user-1" }));
  }
  res.writeHead(404).end();
});

const autumn = http.createServer((req, res) => {
  let size = 0;
  req.on("data", (c) => (size += c.length));
  req.on("end", () => {
    res.writeHead(200, { "content-type": "application/json" });
    res.end(JSON.stringify({ id: "x", got: size }));
  });
});

await new Promise((r) => api.listen(API_PORT, r));
await new Promise((r) => autumn.listen(AUTUMN_PORT, r));

const proxyScript = fileURLToPath(new URL("./quota-proxy.js", import.meta.url));
const proxy = spawn(process.execPath, [proxyScript], {
  env: {
    ...process.env,
    PORT: String(PROXY_PORT),
    API_URL: `http://127.0.0.1:${API_PORT}`,
    AUTUMN_URL: `http://127.0.0.1:${AUTUMN_PORT}`,
    DAILY_LIMIT: String(LIMIT),
    STATE_FILE: STATE,
  },
  stdio: "ignore",
});

await new Promise((r) => setTimeout(r, 1200));

const body = (n) => Buffer.alloc(n, 0x41);
const post = (n) =>
  fetch(`http://127.0.0.1:${PROXY_PORT}/attachments`, {
    method: "POST",
    headers: { "content-type": "multipart/form-data; boundary=x", authorization: "token" },
    body: body(n),
  });

let failed = 0;
const check = (name, cond) => {
  console.log(`${cond ? "OK  " : "FAIL"} ${name}`);
  if (!cond) failed++;
};

const r1 = await post(600);
check(`первая загрузка 600 Б проходит (${r1.status})`, r1.status === 200);

const r2 = await post(600);
check(`вторая 600 Б отклонена (${r2.status})`, r2.status === 413);

const j = await r2.json().catch(() => ({}));
check("ошибка в формате FileTooLarge", j.type === "FileTooLarge");

const r3 = await post(300);
check(`загрузка 300 Б в остаток лимита проходит (${r3.status})`, r3.status === 200);

await new Promise((r) => setTimeout(r, 2600)); // let the state flush
const state = JSON.parse(fs.readFileSync(STATE, "utf8"));
const day = Object.values(state)[0];
check(`счётчик = 900 Б (${JSON.stringify(day)})`, day && day["user-1"] === 900);

proxy.kill();
api.close();
autumn.close();
fs.rmSync(STATE, { force: true });
process.exit(failed === 0 ? 0 : 1);