import Foundation

enum WebUI {
    static let html: String = #"""
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover" />
  <meta name="theme-color" content="#0b0e14" />
  <title>AirBridge</title>
  <style>
    :root {
      --bg: #0b0e14;
      --surface: #131823;
      --surface-2: #192030;
      --border: rgba(255, 255, 255, 0.08);
      --border-strong: rgba(255, 255, 255, 0.16);
      --text: #f3f6fc;
      --muted: #94a3b8;
      --accent: #4f8cff;
      --accent-hover: #6aa0ff;
      --accent-soft: rgba(79, 140, 255, 0.14);
      --success: #34d399;
      --success-soft: rgba(52, 211, 153, 0.14);
      --danger: #f87171;
      --danger-soft: rgba(248, 113, 113, 0.14);
      --radius: 16px;
      --radius-sm: 11px;
    }

    * {
      box-sizing: border-box;
      -webkit-tap-highlight-color: transparent;
    }

    html, body {
      margin: 0;
      padding: 0;
      min-height: 100%;
      background: radial-gradient(circle at top center, #141c2f 0%, var(--bg) 52%);
      color: var(--text);
      font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
      -webkit-font-smoothing: antialiased;
    }

    .container {
      max-width: 720px;
      margin: 0 auto;
      padding: 20px 16px 48px;
    }

    header {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      margin-bottom: 22px;
    }

    .brand {
      display: flex;
      align-items: center;
      gap: 12px;
      min-width: 0;
    }

    .logo {
      width: 42px;
      height: 42px;
      border-radius: 12px;
      background: linear-gradient(135deg, #4f8cff 0%, #2563eb 100%);
      display: grid;
      place-items: center;
      box-shadow: 0 8px 24px rgba(37, 99, 235, 0.35);
      flex-shrink: 0;
    }

    .brand-text {
      min-width: 0;
    }

    .brand-text h1 {
      margin: 0;
      font-size: 19px;
      font-weight: 700;
      letter-spacing: -0.02em;
    }

    .subtitle {
      font-size: 13px;
      color: var(--muted);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
      margin-top: 2px;
    }

    .header-actions {
      display: flex;
      align-items: center;
      gap: 8px;
      flex-shrink: 0;
    }

    .pill {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      padding: 6px 11px;
      border-radius: 999px;
      font-size: 12px;
      font-weight: 600;
      background: var(--success-soft);
      color: var(--success);
      border: 1px solid rgba(52, 211, 153, 0.22);
    }

    .dot {
      width: 7px;
      height: 7px;
      border-radius: 50%;
      background: currentColor;
      box-shadow: 0 0 8px currentColor;
    }

    .icon-btn {
      appearance: none;
      border: 1px solid var(--border);
      background: var(--surface);
      color: var(--text);
      height: 34px;
      padding: 0 11px;
      border-radius: 10px;
      display: inline-flex;
      align-items: center;
      gap: 6px;
      font-size: 12px;
      font-weight: 600;
      cursor: pointer;
      transition: background 0.15s ease, border-color 0.15s ease;
    }

    .icon-btn:hover {
      background: var(--surface-2);
      border-color: var(--border-strong);
    }

    .card {
      background: rgba(19, 24, 35, 0.88);
      backdrop-filter: blur(14px);
      -webkit-backdrop-filter: blur(14px);
      border: 1px solid var(--border);
      border-radius: var(--radius);
      padding: 18px;
      margin-bottom: 16px;
      box-shadow: 0 12px 32px rgba(0, 0, 0, 0.28);
    }

    .card-header {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 10px;
      margin-bottom: 14px;
    }

    .card-title {
      display: flex;
      align-items: center;
      gap: 8px;
      font-size: 15px;
      font-weight: 650;
      margin: 0;
    }

    .count-badge {
      background: var(--surface-2);
      border: 1px solid var(--border);
      color: var(--muted);
      font-size: 12px;
      font-weight: 600;
      padding: 2px 8px;
      border-radius: 999px;
    }

    .dropzone {
      position: relative;
      border: 1.5px dashed rgba(79, 140, 255, 0.42);
      background: rgba(79, 140, 255, 0.05);
      border-radius: 14px;
      padding: 28px 18px;
      text-align: center;
      cursor: pointer;
      transition: border-color 0.16s ease, background 0.16s ease, transform 0.16s ease;
    }

    .dropzone:hover, .dropzone.dragover {
      border-color: var(--accent);
      background: rgba(79, 140, 255, 0.12);
    }

    .dropzone.dragover {
      transform: scale(0.995);
    }

    .dropzone-icon {
      width: 46px;
      height: 46px;
      margin: 0 auto 10px;
      border-radius: 13px;
      background: var(--accent-soft);
      color: var(--accent);
      display: grid;
      place-items: center;
    }

    .dropzone h3 {
      margin: 0 0 4px;
      font-size: 15px;
      font-weight: 600;
    }

    .dropzone p {
      margin: 0;
      font-size: 13px;
      color: var(--muted);
    }

    .upload-list, .file-list {
      display: flex;
      flex-direction: column;
      gap: 10px;
      margin-top: 14px;
    }

    .file-list {
      margin-top: 0;
    }

    .upload-item, .file-item {
      background: var(--surface-2);
      border: 1px solid var(--border);
      border-radius: var(--radius-sm);
      padding: 12px 14px;
    }

    .upload-top {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 10px;
      margin-bottom: 8px;
    }

    .file-name {
      font-size: 14px;
      font-weight: 600;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }

    .file-meta {
      font-size: 12px;
      color: var(--muted);
      margin-top: 2px;
    }

    .status-text {
      font-size: 12px;
      font-weight: 600;
      flex-shrink: 0;
    }

    .status-text.ok { color: var(--success); }
    .status-text.err { color: var(--danger); }
    .status-text.busy { color: var(--accent); }

    .progress-track {
      height: 6px;
      width: 100%;
      background: rgba(255, 255, 255, 0.08);
      border-radius: 999px;
      overflow: hidden;
    }

    .progress-fill {
      height: 100%;
      width: 0%;
      background: linear-gradient(90deg, #4f8cff, #60a5fa);
      border-radius: 999px;
      transition: width 0.12s linear;
    }

    .progress-fill.done {
      background: var(--success);
    }

    .progress-fill.error {
      background: var(--danger);
    }

    .file-item {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
    }

    .file-left {
      display: flex;
      align-items: center;
      gap: 12px;
      min-width: 0;
      flex: 1;
    }

    .ext-badge {
      width: 40px;
      height: 40px;
      border-radius: 10px;
      background: rgba(79, 140, 255, 0.12);
      border: 1px solid rgba(79, 140, 255, 0.24);
      color: #93c5fd;
      display: grid;
      place-items: center;
      font-size: 11px;
      font-weight: 700;
      text-transform: uppercase;
      letter-spacing: 0.03em;
      flex-shrink: 0;
    }

    .file-info {
      min-width: 0;
      flex: 1;
    }

    .download-btn {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      padding: 9px 14px;
      border-radius: 10px;
      background: var(--accent);
      color: #ffffff;
      text-decoration: none;
      font-size: 13px;
      font-weight: 600;
      flex-shrink: 0;
      transition: background 0.15s ease, transform 0.1s ease;
    }

    .download-btn:hover {
      background: var(--accent-hover);
    }

    .download-btn:active {
      transform: scale(0.97);
    }

    .empty-state {
      text-align: center;
      padding: 26px 14px;
      color: var(--muted);
      font-size: 13px;
      border: 1px dashed var(--border);
      border-radius: 12px;
    }

    .pin-card {
      max-width: 390px;
      margin: 44px auto;
      text-align: center;
      padding: 28px 22px;
    }

    .pin-icon {
      width: 52px;
      height: 52px;
      margin: 0 auto 14px;
      border-radius: 14px;
      background: var(--accent-soft);
      color: var(--accent);
      display: grid;
      place-items: center;
    }

    .pin-card h2 {
      margin: 0 0 6px;
      font-size: 19px;
    }

    .pin-card p {
      margin: 0 0 18px;
      font-size: 13px;
      color: var(--muted);
      line-height: 1.45;
    }

    .pin-form {
      display: flex;
      flex-direction: column;
      gap: 12px;
    }

    .pin-input {
      width: 100%;
      text-align: center;
      font-size: 28px;
      font-weight: 700;
      letter-spacing: 0.35em;
      padding: 13px 16px;
      padding-left: calc(16px + 0.35em);
      border-radius: 12px;
      border: 1px solid var(--border-strong);
      background: var(--surface-2);
      color: var(--text);
      outline: none;
    }

    .pin-input:focus {
      border-color: var(--accent);
      box-shadow: 0 0 0 3px rgba(79, 140, 255, 0.22);
    }

    .primary-btn {
      appearance: none;
      border: none;
      border-radius: 12px;
      background: var(--accent);
      color: #ffffff;
      font-size: 15px;
      font-weight: 600;
      padding: 13px 18px;
      cursor: pointer;
      transition: background 0.15s ease;
    }

    .primary-btn:hover {
      background: var(--accent-hover);
    }

    .error-banner {
      margin-top: 10px;
      padding: 10px 12px;
      border-radius: 10px;
      background: var(--danger-soft);
      border: 1px solid rgba(248, 113, 113, 0.28);
      color: #fecaca;
      font-size: 13px;
    }

    .hidden {
      display: none !important;
    }

    footer {
      text-align: center;
      color: var(--muted);
      font-size: 12px;
      margin-top: 24px;
      opacity: 0.75;
    }

    @media (max-width: 480px) {
      .container { padding: 14px 12px 36px; }
      .file-item { flex-direction: column; align-items: stretch; }
      .download-btn { justify-content: center; }
    }
  </style>
</head>
<body>
  <div class="container">
    <header>
      <div class="brand">
        <div class="logo" aria-hidden="true">
          <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="white" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">
            <path d="M4 17a8 8 0 0 1 16 0" />
            <path d="M8 17a4 4 0 0 1 8 0" />
            <circle cx="12" cy="17" r="1.4" fill="white" stroke="none" />
            <path d="M12 3v4" />
            <path d="m9.5 5.5 2.5-2.5 2.5 2.5" />
          </svg>
        </div>
        <div class="brand-text">
          <h1>AirBridge</h1>
          <div class="subtitle" id="hostSubtitle">Connecting to Mac…</div>
        </div>
      </div>
      <div class="header-actions">
        <span class="pill"><span class="dot"></span>Local Wi-Fi</span>
        <button id="lockBtn" class="icon-btn hidden" type="button" title="Lock session">
          <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">
            <rect x="3" y="11" width="18" height="11" rx="2" />
            <path d="M7 11V7a5 5 0 0 1 10 0v4" />
          </svg>
          Lock
        </button>
      </div>
    </header>

    <section id="pinGate" class="card pin-card hidden">
      <div class="pin-icon" aria-hidden="true">
        <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">
          <rect x="3" y="11" width="18" height="11" rx="2" />
          <path d="M7 11V7a5 5 0 0 1 10 0v4" />
        </svg>
      </div>
      <h2>PIN Protected</h2>
      <p>Enter the 4-digit PIN displayed in AirBridge on the Mac to send or download files.</p>
      <form id="pinForm" class="pin-form" autocomplete="off">
        <input id="pinInput" class="pin-input" type="password" inputmode="numeric" pattern="[0-9]*" maxlength="4" placeholder="••••" required />
        <button class="primary-btn" type="submit">Unlock AirBridge</button>
      </form>
      <div id="pinError" class="error-banner hidden"></div>
    </section>

    <main id="appMain" class="hidden">
      <section class="card">
        <div class="card-header">
          <h2 class="card-title">
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="#4f8cff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">
              <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4" />
              <polyline points="17 8 12 3 7 8" />
              <line x1="12" y1="3" x2="12" y2="15" />
            </svg>
            Send to Mac
          </h2>
          <span class="count-badge">Saved to ~/Downloads/AirBridge</span>
        </div>

        <div id="dropzone" class="dropzone" role="button" tabindex="0" aria-label="Choose or drop files to upload">
          <div class="dropzone-icon" aria-hidden="true">
            <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">
              <path d="M12 16V4" />
              <path d="m7 9 5-5 5 5" />
              <path d="M4 20h16" />
            </svg>
          </div>
          <h3>Tap to choose files or drop them here</h3>
          <p>Photos, videos, documents, archives — transferred directly over Wi-Fi</p>
          <input id="fileInput" type="file" multiple class="hidden" />
        </div>

        <div id="uploadList" class="upload-list hidden"></div>
      </section>

      <section class="card">
        <div class="card-header">
          <h2 class="card-title">
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="#34d399" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">
              <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4" />
              <polyline points="7 10 12 15 17 10" />
              <line x1="12" y1="15" x2="12" y2="3" />
            </svg>
            Shared from Mac
            <span id="sharedCount" class="count-badge">0</span>
          </h2>
          <button id="refreshBtn" class="icon-btn" type="button">
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">
              <polyline points="23 4 23 10 17 10" />
              <path d="M20.49 15a9 9 0 1 1-2.12-9.36L23 10" />
            </svg>
            Refresh
          </button>
        </div>

        <div id="fileList" class="file-list">
          <div class="empty-state">Loading shared files…</div>
        </div>
      </section>
    </main>

    <footer>AirBridge · Direct LAN transfer · No cloud, no internet required</footer>
  </div>

  <script>
    (() => {
      const hostSubtitle = document.getElementById('hostSubtitle');
      const pinGate = document.getElementById('pinGate');
      const pinForm = document.getElementById('pinForm');
      const pinInput = document.getElementById('pinInput');
      const pinError = document.getElementById('pinError');
      const lockBtn = document.getElementById('lockBtn');
      const appMain = document.getElementById('appMain');
      const dropzone = document.getElementById('dropzone');
      const fileInput = document.getElementById('fileInput');
      const uploadList = document.getElementById('uploadList');
      const fileList = document.getElementById('fileList');
      const sharedCount = document.getElementById('sharedCount');
      const refreshBtn = document.getElementById('refreshBtn');

      let pinRequired = false;
      let currentPin = sessionStorage.getItem('airbridge_pin') || '';
      let pollTimer = null;
      let uploadQueue = [];
      let isUploading = false;

      function formatBytes(bytes) {
        if (!Number.isFinite(bytes) || bytes < 0) return '0 B';
        if (bytes < 1024) return bytes + ' B';
        const units = ['KB', 'MB', 'GB', 'TB'];
        let value = bytes / 1024;
        let idx = 0;
        while (value >= 1024 && idx < units.length - 1) {
          value /= 1024;
          idx++;
        }
        return (value >= 10 ? value.toFixed(1) : value.toFixed(2)) + ' ' + units[idx];
      }

      function extensionLabel(name) {
        const idx = name.lastIndexOf('.');
        if (idx <= 0 || idx === name.length - 1) return 'FILE';
        return name.slice(idx + 1).slice(0, 4).toUpperCase();
      }

      function authHeaders() {
        const headers = {};
        if (currentPin) headers['X-Pin'] = currentPin;
        return headers;
      }

      function showPinGate(message) {
        stopPolling();
        appMain.classList.add('hidden');
        pinGate.classList.remove('hidden');
        lockBtn.classList.add('hidden');
        if (message) {
          pinError.textContent = message;
          pinError.classList.remove('hidden');
        } else {
          pinError.classList.add('hidden');
        }
        pinInput.focus();
      }

      function showMainApp() {
        pinGate.classList.add('hidden');
        pinError.classList.add('hidden');
        appMain.classList.remove('hidden');
        if (pinRequired) {
          lockBtn.classList.remove('hidden');
        } else {
          lockBtn.classList.add('hidden');
        }
        startPolling();
      }

      function startPolling() {
        stopPolling();
        pollTimer = setInterval(() => {
          loadSharedFiles(true);
        }, 4000);
      }

      function stopPolling() {
        if (pollTimer) {
          clearInterval(pollTimer);
          pollTimer = null;
        }
      }

      async function bootstrap() {
        try {
          const res = await fetch('/api/info', { cache: 'no-store' });
          if (!res.ok) throw new Error('Server unavailable');
          const info = await res.json();
          pinRequired = Boolean(info.pinRequired);
          hostSubtitle.textContent = info.name ? ('Connected to ' + info.name) : 'Connected to Mac';

          if (pinRequired && !currentPin) {
            showPinGate('');
            return;
          }
          await loadSharedFiles(false);
        } catch (err) {
          hostSubtitle.textContent = 'Connection error — tap Refresh';
        }
      }

      async function loadSharedFiles(silent) {
        try {
          const res = await fetch('/api/files', {
            headers: authHeaders(),
            cache: 'no-store'
          });
          if (res.status === 401) {
            pinRequired = true;
            currentPin = '';
            sessionStorage.removeItem('airbridge_pin');
            showPinGate(silent ? 'Session locked. Please re-enter the PIN.' : 'Incorrect PIN. Please try again.');
            return false;
          }
          if (!res.ok) throw new Error('Failed to load files');
          const files = await res.json();
          showMainApp();
          renderSharedFiles(Array.isArray(files) ? files : []);
          return true;
        } catch (err) {
          if (!silent) {
            fileList.innerHTML = '<div class="empty-state">Unable to reach AirBridge on Mac.</div>';
          }
          return false;
        }
      }

      function renderSharedFiles(files) {
        sharedCount.textContent = String(files.length);
        fileList.innerHTML = '';

        if (files.length === 0) {
          const empty = document.createElement('div');
          empty.className = 'empty-state';
          empty.textContent = 'No files shared yet. Drop files onto AirBridge on your Mac to share them here.';
          fileList.appendChild(empty);
          return;
        }

        for (const file of files) {
          const row = document.createElement('div');
          row.className = 'file-item';

          const left = document.createElement('div');
          left.className = 'file-left';

          const badge = document.createElement('div');
          badge.className = 'ext-badge';
          badge.textContent = extensionLabel(file.name || '');

          const info = document.createElement('div');
          info.className = 'file-info';

          const nameEl = document.createElement('div');
          nameEl.className = 'file-name';
          nameEl.textContent = file.name || 'Unnamed file';
          nameEl.title = file.name || '';

          const metaEl = document.createElement('div');
          metaEl.className = 'file-meta';
          metaEl.textContent = formatBytes(file.size) + (file.mime ? (' · ' + file.mime) : '');

          info.appendChild(nameEl);
          info.appendChild(metaEl);
          left.appendChild(badge);
          left.appendChild(info);

          const link = document.createElement('a');
          link.className = 'download-btn';
          const pinQuery = currentPin ? ('?pin=' + encodeURIComponent(currentPin)) : '';
          link.href = '/files/' + encodeURIComponent(file.id) + pinQuery;
          link.setAttribute('download', file.name || 'download');
          link.innerHTML = '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/></svg>Download';

          row.appendChild(left);
          row.appendChild(link);
          fileList.appendChild(row);
        }
      }

      function enqueueUploads(fileListInput) {
        const files = Array.from(fileListInput || []);
        if (!files.length) return;
        uploadList.classList.remove('hidden');

        for (const file of files) {
          const item = createUploadRow(file);
          uploadQueue.push({ file, item });
        }
        processQueue();
      }

      function createUploadRow(file) {
        const wrap = document.createElement('div');
        wrap.className = 'upload-item';

        const top = document.createElement('div');
        top.className = 'upload-top';

        const left = document.createElement('div');
        left.style.minWidth = '0';

        const nameEl = document.createElement('div');
        nameEl.className = 'file-name';
        nameEl.textContent = file.name;

        const metaEl = document.createElement('div');
        metaEl.className = 'file-meta';
        metaEl.textContent = formatBytes(file.size) + ' · Waiting…';

        left.appendChild(nameEl);
        left.appendChild(metaEl);

        const statusEl = document.createElement('div');
        statusEl.className = 'status-text busy';
        statusEl.textContent = 'Queued';

        top.appendChild(left);
        top.appendChild(statusEl);

        const track = document.createElement('div');
        track.className = 'progress-track';
        const fill = document.createElement('div');
        fill.className = 'progress-fill';
        track.appendChild(fill);

        wrap.appendChild(top);
        wrap.appendChild(track);
        uploadList.prepend(wrap);

        return { metaEl, statusEl, fill };
      }

      function processQueue() {
        if (isUploading || uploadQueue.length === 0) return;
        const next = uploadQueue.shift();
        isUploading = true;
        uploadSingleFile(next.file, next.item).finally(() => {
          isUploading = false;
          processQueue();
        });
      }

      function uploadSingleFile(file, ui) {
        return new Promise((resolve) => {
          const xhr = new XMLHttpRequest();
          const startTime = Date.now();
          xhr.open('POST', '/api/upload', true);
          xhr.setRequestHeader('X-Filename', encodeURIComponent(file.name));
          xhr.setRequestHeader('Content-Type', file.type || 'application/octet-stream');
          if (currentPin) {
            xhr.setRequestHeader('X-Pin', currentPin);
          }

          xhr.upload.onprogress = (evt) => {
            if (evt.lengthComputable && evt.total > 0) {
              const pct = Math.min(100, Math.round((evt.loaded / evt.total) * 100));
              const elapsedSec = Math.max(0.1, (Date.now() - startTime) / 1000);
              const speed = evt.loaded / elapsedSec;
              ui.fill.style.width = pct + '%';
              ui.statusEl.textContent = pct + '%';
              ui.metaEl.textContent = formatBytes(evt.loaded) + ' / ' + formatBytes(evt.total) + ' · ' + formatBytes(speed) + '/s';
            }
          };

          xhr.onload = () => {
            if (xhr.status >= 200 && xhr.status < 300) {
              ui.fill.style.width = '100%';
              ui.fill.classList.add('done');
              ui.statusEl.className = 'status-text ok';
              ui.statusEl.textContent = 'Sent';
              ui.metaEl.textContent = formatBytes(file.size) + ' · Saved to Mac';
            } else if (xhr.status === 401) {
              ui.fill.classList.add('error');
              ui.statusEl.className = 'status-text err';
              ui.statusEl.textContent = 'PIN required';
              ui.metaEl.textContent = 'Unlock with the current PIN and retry';
              currentPin = '';
              sessionStorage.removeItem('airbridge_pin');
              showPinGate('PIN changed or expired. Enter the 4-digit PIN.');
            } else {
              ui.fill.classList.add('error');
              ui.statusEl.className = 'status-text err';
              ui.statusEl.textContent = 'Failed (' + xhr.status + ')';
              ui.metaEl.textContent = 'Upload failed';
            }
            resolve();
          };

          xhr.onerror = () => {
            ui.fill.classList.add('error');
            ui.statusEl.className = 'status-text err';
            ui.statusEl.textContent = 'Network error';
            ui.metaEl.textContent = 'Check Wi-Fi connection';
            resolve();
          };

          ui.statusEl.textContent = '0%';
          ui.metaEl.textContent = 'Starting upload…';
          xhr.send(file);
        });
      }

      pinForm.addEventListener('submit', async (e) => {
        e.preventDefault();
        const entered = pinInput.value.trim();
        if (!entered) return;
        currentPin = entered;
        const ok = await loadSharedFiles(false);
        if (ok) {
          sessionStorage.setItem('airbridge_pin', currentPin);
          pinInput.value = '';
        } else {
          pinInput.select();
        }
      });

      lockBtn.addEventListener('click', () => {
        currentPin = '';
        sessionStorage.removeItem('airbridge_pin');
        showPinGate('');
      });

      refreshBtn.addEventListener('click', () => {
        loadSharedFiles(false);
      });

      dropzone.addEventListener('click', () => fileInput.click());
      dropzone.addEventListener('keydown', (e) => {
        if (e.key === 'Enter' || e.key === ' ') {
          e.preventDefault();
          fileInput.click();
        }
      });

      fileInput.addEventListener('change', () => {
        enqueueUploads(fileInput.files);
        fileInput.value = '';
      });

      ['dragenter', 'dragover'].forEach((evtName) => {
        dropzone.addEventListener(evtName, (e) => {
          e.preventDefault();
          e.stopPropagation();
          dropzone.classList.add('dragover');
        });
      });

      ['dragleave', 'drop'].forEach((evtName) => {
        dropzone.addEventListener(evtName, (e) => {
          e.preventDefault();
          e.stopPropagation();
          dropzone.classList.remove('dragover');
        });
      });

      dropzone.addEventListener('drop', (e) => {
        if (e.dataTransfer && e.dataTransfer.files) {
          enqueueUploads(e.dataTransfer.files);
        }
      });

      bootstrap();
    })();
  </script>
</body>
</html>
"""#
}
