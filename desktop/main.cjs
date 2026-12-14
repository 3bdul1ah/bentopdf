const { app, BrowserWindow, net, protocol, session } = require('electron');
const { stat } = require('node:fs/promises');
const path = require('node:path');
const { pathToFileURL } = require('node:url');

const scheme = 'app';
const hostname = 'bentopdf';
const startUrl = `${scheme}://${hostname}/`;
const site = path.join(__dirname, 'site');
const policy = [
  "default-src 'self'",
  "script-src 'self' 'unsafe-eval' blob:",
  "worker-src 'self' blob:",
  "style-src 'self' 'unsafe-inline'",
  "img-src 'self' data: blob:",
  "font-src 'self' data: blob:",
  "connect-src 'self' blob: data:",
  "frame-src 'self' blob:",
  "object-src 'none'",
  "base-uri 'self'",
  "form-action 'self'",
  "frame-ancestors 'self'",
].join('; ');

protocol.registerSchemesAsPrivileged([{
  scheme,
  privileges: {
    standard: true,
    secure: true,
    supportFetchAPI: true,
    corsEnabled: true,
    stream: true,
  },
}]);

app.setName('BentoPDF');

function isAppUrl(url) {
  return url.protocol === `${scheme}:` && url.host === hostname &&
    !url.username && !url.password;
}

async function loadAsset(request) {
  const url = new URL(request.url);
  if (!isAppUrl(url) || !['GET', 'HEAD'].includes(request.method)) {
    return new Response(null, { status: 403 });
  }

  let pathname;
  try {
    pathname = decodeURIComponent(url.pathname);
  } catch {
    return new Response(null, { status: 400 });
  }
  if (pathname.includes('\\') || pathname.includes('\0')) {
    return new Response(null, { status: 400 });
  }

  const file = path.resolve(site, `.${pathname.endsWith('/') ? pathname + 'index.html' : pathname}`);
  const relative = path.relative(site, file);
  if (relative === '..' || relative.startsWith(`..${path.sep}`) || path.isAbsolute(relative)) {
    return new Response(null, { status: 403 });
  }
  const info = await stat(file).catch(() => null);
  if (!info?.isFile()) return new Response(null, { status: 404 });

  const requestHeaders = new Headers();
  const range = request.headers.get('range');
  if (range) requestHeaders.set('range', range);
  const response = await net.fetch(pathToFileURL(file).href, { headers: requestHeaders });
  const headers = new Headers(response.headers);
  headers.set('Content-Security-Policy', policy);
  headers.set('Cross-Origin-Opener-Policy', 'same-origin');
  headers.set('Cross-Origin-Embedder-Policy', 'require-corp');
  headers.set('Cross-Origin-Resource-Policy', 'same-origin');
  headers.set('X-Content-Type-Options', 'nosniff');

  return new Response(request.method === 'HEAD' ? null : response.body, {
    status: response.status,
    headers,
  });
}

function openWindow() {
  const window = new BrowserWindow({
    width: 1230,
    height: 860,
    title: 'BentoPDF',
    icon: path.join(site, 'images', 'favicon-512x512.png'),
    autoHideMenuBar: true,
    webPreferences: {
      sandbox: true,
      contextIsolation: true,
      nodeIntegration: false,
    },
  });
  window.webContents.on('will-navigate', (event, url) => {
    if (!isAppUrl(new URL(url))) event.preventDefault();
  });
  window.webContents.setWindowOpenHandler(({ url }) => {
    const target = new URL(url);
    if (isAppUrl(target)) void window.loadURL(target.href);
    return { action: 'deny' };
  });
  void window.loadURL(startUrl);
}

if (!app.requestSingleInstanceLock()) {
  app.quit();
} else {
  app.on('second-instance', () => {
    const [window] = BrowserWindow.getAllWindows();
    if (!window) return openWindow();
    if (window.isMinimized()) window.restore();
    window.focus();
  });
  app.whenReady().then(() => {
    protocol.handle(scheme, loadAsset);
    session.defaultSession.webRequest.onBeforeRequest(
      { urls: ['http://*/*', 'https://*/*', 'ws://*/*', 'wss://*/*'] },
      (_details, callback) => callback({ cancel: true })
    );
    session.defaultSession.setPermissionRequestHandler((_contents, _permission, answer) => answer(false));
    session.defaultSession.setPermissionCheckHandler(() => false);
    openWindow();
  });
  app.on('window-all-closed', () => app.quit());
}
