// FemboyClub desktop shell (Electron).
// Loads the self-hosted web client in a native window.
// Server URL resolution order: --url=..., config.json next to the app, FC_URL env, default.

const { app, BrowserWindow, shell, session, dialog } = require("electron");
const path = require("node:path");
const fs = require("node:fs");

const DEFAULT_URL = "https://femboyclub.91-216-46-204.sslip.io";

function resolveUrl() {
  const arg = process.argv.find((a) => a.startsWith("--url="));
  if (arg) return arg.slice("--url=".length);

  try {
    const cfgPath = path.join(path.dirname(app.getPath("exe")), "config.json");
    if (fs.existsSync(cfgPath)) {
      const cfg = JSON.parse(fs.readFileSync(cfgPath, "utf-8"));
      if (cfg.url) return cfg.url;
    }
  } catch (_) {
    /* ignore broken config */
  }

  return process.env.FC_URL || DEFAULT_URL;
}

const APP_URL = resolveUrl();
let mainWindow = null;

const gotLock = app.requestSingleInstanceLock();
if (!gotLock) {
  app.quit();
} else {
  app.on("second-instance", () => {
    if (mainWindow) {
      if (mainWindow.isMinimized()) mainWindow.restore();
      mainWindow.focus();
    }
  });
}

app.setAppUserModelId("fun.femboyclub.desktop");

function createWindow() {
  mainWindow = new BrowserWindow({
    width: 1280,
    height: 800,
    minWidth: 900,
    minHeight: 600,
    title: "FemboyClub",
    backgroundColor: "#0b0612",
    autoHideMenuBar: true,
    icon: path.join(__dirname, "icon.ico"),
    webPreferences: {
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: true,
      spellcheck: true,
    },
  });

  mainWindow.loadURL(APP_URL);

  // External links open in the default browser, never inside the app.
  mainWindow.webContents.setWindowOpenHandler(({ url }) => {
    if (/^https?:\/\//i.test(url)) shell.openExternal(url);
    return { action: "deny" };
  });

  mainWindow.webContents.on("will-navigate", (event, url) => {
    if (!url.startsWith(APP_URL)) {
      event.preventDefault();
      shell.openExternal(url);
    }
  });

  // Microphone/camera/notifications must work for voice channels.
  session.defaultSession.setPermissionRequestHandler(
    (_wc, permission, callback) => {
      const allowed = [
        "media",
        "mediaKeySystem",
        "notifications",
        "clipboard-read",
        "clipboard-sanitized-write",
        "fullscreen",
      ];
      callback(allowed.includes(permission));
    },
  );

  mainWindow.on("closed", () => {
    mainWindow = null;
  });
}

app.whenReady().then(() => {
  createWindow();

  app.on("activate", () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on("window-all-closed", () => {
  if (process.platform !== "darwin") app.quit();
});

// Never let a broken URL leave the user with a blank window.
app.on("web-contents-created", (_event, contents) => {
  contents.on("did-fail-load", (_e, code, description, url, isMainFrame) => {
    if (isMainFrame && code !== -3) {
      dialog.showErrorBox(
        "FemboyClub",
        `Не удалось открыть ${url}\n\n${description} (${code})\n\nПроверь, что сервер запущен и домен отвечает.`,
      );
    }
  });
});