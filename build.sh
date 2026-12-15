#!/usr/bin/env zsh
set -euo pipefail

SCRIPT_DIR="${0:A:h}"
APP_NAME="AirBridge"
BUILD_DIR="${SCRIPT_DIR}/build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
BINARY_PATH="${MACOS_DIR}/${APP_NAME}"

ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macosx13.0"
SDK_PATH="$(xcrun --show-sdk-path --sdk macosx)"

INSTALL=false
for arg in "$@"; do
  case "$arg" in
    --install)
      INSTALL=true
      ;;
    --help|-h)
      echo "Usage: ./build.sh [--install]"
      echo "  --install   Copy built AirBridge.app to /Applications"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

echo "==> Building ${APP_NAME} (${TARGET})..."

rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

SOURCES=(${SCRIPT_DIR}/Sources/*.swift)

swiftc \
  -swift-version 6 \
  -O \
  -parse-as-library \
  -target "${TARGET}" \
  -sdk "${SDK_PATH}" \
  -framework AppKit \
  -framework SwiftUI \
  -framework Network \
  -framework CoreImage \
  -framework UniformTypeIdentifiers \
  -framework SystemConfiguration \
  -framework Combine \
  -framework Foundation \
  "${SOURCES[@]}" \
  -o "${BINARY_PATH}"

cp "${SCRIPT_DIR}/Resources/Info.plist" "${CONTENTS_DIR}/Info.plist"
chmod +x "${BINARY_PATH}"

echo "==> Ad-hoc code signing ${APP_NAME}.app..."
codesign --force --deep --sign - "${APP_BUNDLE}" >/dev/null

echo "==> Build succeeded: ${APP_BUNDLE}"

if [[ "${INSTALL}" == true ]]; then
  DEST="/Applications/${APP_NAME}.app"
  echo "==> Installing to ${DEST}..."
  rm -rf "${DEST}"
  cp -R "${APP_BUNDLE}" "${DEST}"
  echo "==> Installed: ${DEST}"
fi

echo "Run with: open \"${APP_BUNDLE}\""
