#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="TokenBar"
EXECUTABLE_NAME="TokenBarApp"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
INFO_PLIST_SOURCE="${ROOT_DIR}/Resources/Info.plist"

echo "Building ${EXECUTABLE_NAME} in release mode..."
swift build -c release --package-path "${ROOT_DIR}"

BIN_DIR="$(swift build -c release --package-path "${ROOT_DIR}" --show-bin-path)"
EXECUTABLE_PATH="${BIN_DIR}/${EXECUTABLE_NAME}"

if [[ ! -x "${EXECUTABLE_PATH}" ]]; then
  echo "Missing executable at ${EXECUTABLE_PATH}" >&2
  exit 1
fi

rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${EXECUTABLE_PATH}" "${MACOS_DIR}/${EXECUTABLE_NAME}"
cp "${INFO_PLIST_SOURCE}" "${CONTENTS_DIR}/Info.plist"
chmod 755 "${MACOS_DIR}/${EXECUTABLE_NAME}"

if [[ -n "${CODESIGN_IDENTITY:-}" ]]; then
  codesign --force --deep --sign "${CODESIGN_IDENTITY}" "${APP_BUNDLE}"
fi

echo "Created ${APP_BUNDLE}"
