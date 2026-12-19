#!/bin/bash
set -euo pipefail

REPO="OmTasg/Mac-Tetris"
ASSET_NAME="Stacker-macOS.zip"
APP_NAME="Stacker.app"

if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "Error: Stacker is a macOS application." >&2
    exit 1
fi

if [[ -n "${STACKER_VERSION:-}" ]]; then
    TAG="v${STACKER_VERSION#v}"
    DOWNLOAD_URL="https://github.com/${REPO}/releases/download/${TAG}/${ASSET_NAME}"
else
    DOWNLOAD_URL="https://github.com/${REPO}/releases/latest/download/${ASSET_NAME}"
fi

if [[ -w "/Applications" ]]; then
    INSTALL_DIR="/Applications"
else
    INSTALL_DIR="$HOME/Applications"
    mkdir -p "$INSTALL_DIR"
fi
TARGET_APP="${INSTALL_DIR}/${APP_NAME}"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/stacker-install.XXXXXX")"
cleanup() {
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo "Downloading Stacker..."
curl -fL --progress-bar "$DOWNLOAD_URL" -o "${TMP_DIR}/${ASSET_NAME}"

echo "Extracting ${APP_NAME}..."
/usr/bin/ditto -xk "${TMP_DIR}/${ASSET_NAME}" "${TMP_DIR}/extracted"

STAGED_APP="${TMP_DIR}/extracted/${APP_NAME}"
if [[ ! -x "${STAGED_APP}/Contents/MacOS/Stacker" ]]; then
    echo "Error: Downloaded archive does not contain a valid ${APP_NAME}." >&2
    exit 1
fi

# Close any running Stacker instance cleanly before replacing
if pgrep -f "${APP_NAME}/Contents/MacOS/Stacker" >/dev/null 2>&1; then
    echo "Closing running Stacker instance..."
    osascript -e 'tell application id "com.omtasgaonkar.stacker" to quit' >/dev/null 2>&1 || true
    sleep 1
    pkill -f "${APP_NAME}/Contents/MacOS/Stacker" >/dev/null 2>&1 || true
fi

echo "Installing to ${TARGET_APP}..."
BACKUP_APP="${TMP_DIR}/Stacker.app.bak"
if [[ -e "$TARGET_APP" ]]; then
    mv "$TARGET_APP" "$BACKUP_APP"
fi

if /usr/bin/ditto "$STAGED_APP" "$TARGET_APP"; then
    rm -rf "$BACKUP_APP"
else
    if [[ -e "$BACKUP_APP" ]]; then
        mv "$BACKUP_APP" "$TARGET_APP" || true
    fi
    echo "Error: Failed to install ${TARGET_APP}." >&2
    exit 1
fi

# Remove quarantine attributes so Gatekeeper does not block first launch
/usr/bin/xattr -cr "$TARGET_APP" >/dev/null 2>&1 || true

echo "Installed Stacker to ${TARGET_APP} (auto-updates enabled)."
echo "Launching Stacker..."
open -n "$TARGET_APP"
