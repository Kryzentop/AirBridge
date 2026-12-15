<div align="center">
  <img src="./assets/banner.png" alt="AirBridge banner" width="100%" />
</div>
<p align="center">
  <a href="https://github.com/Kryzentop/AirBridge/actions/workflows/ci.yml"><img src="https://github.com/Kryzentop/AirBridge/actions/workflows/ci.yml/badge.svg" alt="AirBridge CI" /></a>
</p>

<div align="center">
  <a href="https://github.com/Kryzentop/AirBridge/releases/latest"><img src="https://img.shields.io/badge/Download-v1.0.0%20(macOS%20Apple%20Silicon)-238636?style=for-the-badge&logo=apple&logoColor=white" alt="Download AirBridge v1.0.0" /></a>
</div>

### Install via Homebrew

```bash
brew tap Kryzentop/tap
brew install --cask --no-quarantine airbridge
```


# AirBridge

**Universal local-network AirDrop alternative for macOS.**  
Transfer files at full Wi-Fi speed between your Mac and Android, Windows, Linux, or iPhone — no cables, no cloud accounts, no companion apps, and zero internet required.

---

## Features

- **Native macOS Menu-Bar App** — Lightweight Swift 6 (`SwiftUI` + `AppKit`) popover that lives quietly in the menu bar (`LSUIElement`) without cluttering the Dock.
- **Instant QR Code & 1-Click URL** — Automatically detects your active LAN IPv4 address (`en0` / `en1`) and renders a crisp Retina QR code via `CoreImage`.
- **Two-Way Local Transfers**
  - **Mac → Any Device:** Drag & drop files into the AirBridge popover (or click *Browse…*) and download them instantly from any browser.
  - **Any Device → Mac:** Upload multiple files from a phone or PC with live progress bars and transfer speed indicators; saved automatically to `~/Downloads/AirBridge/`.
- **Zero-Dependency Local HTTP/1.1 Server** — Built directly on Apple's `Network.framework` (`NWListener` + `NWConnection`) with chunked disk streaming for both uploads and downloads so large videos and archives use minimal RAM.
- **100% Offline Web UI** — Mobile-first dark interface embedded directly into the binary with zero external CDNs, fonts, or scripts.
- **Optional 4-Digit PIN Protection** — Gate downloads, file listings, and uploads behind a one-click 4-digit PIN with constant-time validation and instant PIN regeneration.

---

## How It Works

1. Launch **AirBridge** on your Mac. It starts a local HTTP/1.1 server on port `8765` bound to your Wi-Fi/LAN interface.
2. Scan the QR code with your phone camera (or open `http://<mac-ip>:8765` in any browser on the same network).
3. Drop files into the macOS menu-bar popover to share them, or select/drop files in the browser to send them straight to `~/Downloads/AirBridge/`.

### Local HTTP Endpoints

| Method & Path | Description |
| --- | --- |
| `GET /` | Serves the embedded responsive dark Web UI |
| `GET /api/info` | Returns Mac display name and whether PIN mode is active |
| `GET /api/files` | Returns JSON metadata (`id`, `name`, `size`, `mime`) for shared files |
| `GET /files/:id` | Streams a shared file with RFC 5987 `Content-Disposition` & `Content-Type` |
| `POST /api/upload` | Streams raw upload body using `X-Filename` into `~/Downloads/AirBridge/` |

---

## Security & Privacy

- **LAN-Only & Offline:** AirBridge never uploads files to any third-party server, relay, or cloud. Traffic stays strictly on your local network.
- **4-Digit PIN Mode:** When enabled in the popover, every `/api/files`, `/files/:id`, and `/api/upload` request must supply a valid PIN via the `X-Pin` header or `?pin=` query parameter.
- **Path Traversal Protection:** Uploaded filenames are percent-decoded, stripped of path separators, control characters, and leading dots, verified against the canonical `~/Downloads/AirBridge/` path, staged to a temporary file, and atomically moved into place with collision-safe deduplication.

---

## Build & Run

### Requirements
- macOS 13.0 (Ventura) or later
- Xcode Command Line Tools (`swiftc` with Swift 6 support)

### Build from Source

```zsh
chmod +x build.sh
./build.sh
```

Launch the compiled app bundle:

```zsh
open build/AirBridge.app
```

Install directly to `/Applications`:

```zsh
./build.sh --install
open /Applications/AirBridge.app
```

> **Local Network Permission:** On macOS Sequoia and newer, click **Allow** when macOS asks whether AirBridge may find and communicate with devices on your local network.

---

## Project Structure

```text
AirBridge/
├── Sources/
│   ├── AirBridgeApp.swift      # NSStatusItem menu bar controller & SwiftUI popover
│   ├── LocalHTTPServer.swift   # Network.framework HTTP/1.1 streaming server
│   ├── NetworkUtils.swift      # getifaddrs LAN IPv4 detection & device naming
│   ├── QRCodeGenerator.swift   # CoreImage Retina QR code renderer
│   ├── TransferStore.swift     # Shared/received state, PIN auth, safe file storage
│   └── WebUI.swift             # Embedded offline mobile-first dark Web UI
├── Resources/
│   └── Info.plist              # macOS bundle metadata (LSUIElement, Local Network usage)
├── build.sh                    # Single-command swiftc build & ad-hoc codesign script
├── LICENSE                     # MIT License
└── README.md
```

---

## License

MIT License — Copyright (c) 2026 Edgar / Kryzentop. See [LICENSE](LICENSE) for details.
