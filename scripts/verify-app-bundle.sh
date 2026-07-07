#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_BUNDLE="${ROOT_DIR}/dist/TokenBar.app"
INFO_PLIST="${APP_BUNDLE}/Contents/Info.plist"
EXECUTABLE="${APP_BUNDLE}/Contents/MacOS/TokenBarApp"
PLIST_BUDDY="/usr/libexec/PlistBuddy"

if [[ ! -d "${APP_BUNDLE}" ]]; then
  echo "Missing app bundle: ${APP_BUNDLE}" >&2
  exit 1
fi

if [[ ! -x "${EXECUTABLE}" ]]; then
  echo "Missing executable: ${EXECUTABLE}" >&2
  exit 1
fi

plutil -lint "${INFO_PLIST}" >/dev/null

if [[ "$("${PLIST_BUDDY}" -c "Print :CFBundleExecutable" "${INFO_PLIST}")" != "TokenBarApp" ]]; then
  echo "CFBundleExecutable must be TokenBarApp" >&2
  exit 1
fi

if [[ "$("${PLIST_BUDDY}" -c "Print :CFBundlePackageType" "${INFO_PLIST}")" != "APPL" ]]; then
  echo "CFBundlePackageType must be APPL" >&2
  exit 1
fi

if [[ "$("${PLIST_BUDDY}" -c "Print :LSUIElement" "${INFO_PLIST}")" != "true" ]]; then
  echo "LSUIElement must be true" >&2
  exit 1
fi

echo "Verified ${APP_BUNDLE}"
