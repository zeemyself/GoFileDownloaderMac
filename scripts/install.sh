#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

PROJECT="$REPO_ROOT/GoFileDownloader.xcodeproj"
SCHEME="GoFileDownloader"
APP_NAME="GoFileDownloader.app"
PROCESS_NAME="${APP_NAME%.app}"
CONFIGURATION="${CONFIGURATION:-Release}"
DERIVED_DATA_PATH="${DERIVED_DATA_PATH:-$REPO_ROOT/build}"
INSTALL_DIR="${INSTALL_DIR:-/Applications}"

APP_SRC="$DERIVED_DATA_PATH/Build/Products/$CONFIGURATION/$APP_NAME"
APP_DST="$INSTALL_DIR/$APP_NAME"

if [[ ! -d "$INSTALL_DIR" ]]; then
  echo "Error: Install directory does not exist: $INSTALL_DIR" >&2
  exit 1
fi

if [[ ! -w "$INSTALL_DIR" ]]; then
  echo "Error: Install directory is not writable: $INSTALL_DIR" >&2
  exit 1
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "Error: xcodebuild not found. Please install Xcode." >&2
  exit 1
fi

echo "Building $SCHEME ($CONFIGURATION)..."
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination 'generic/platform=macOS' \
  -derivedDataPath "$DERIVED_DATA_PATH" \
  build

if [[ ! -d "$APP_SRC" ]]; then
  echo "Error: Built app not found at: $APP_SRC" >&2
  exit 1
fi

STAGING_DIR="$(mktemp -d "$INSTALL_DIR/.${PROCESS_NAME}.install.XXXXXX")"
STAGED_APP="$STAGING_DIR/$APP_NAME"
BACKUP_APP="$STAGING_DIR/${APP_NAME}.bak"

cleanup() {
  rm -rf "$STAGING_DIR"
}
trap cleanup EXIT

echo "Installing $APP_NAME to $APP_DST..."
ditto "$APP_SRC" "$STAGED_APP"

if [[ -e "$APP_DST" || -L "$APP_DST" ]]; then
  mv "$APP_DST" "$BACKUP_APP"
fi

if ! mv "$STAGED_APP" "$APP_DST"; then
  if [[ -e "$BACKUP_APP" || -L "$BACKUP_APP" ]]; then
    mv "$BACKUP_APP" "$APP_DST"
  fi
  echo "Error: Failed to install $APP_DST" >&2
  exit 1
fi

codesign --verify --deep --strict "$APP_DST"

echo "Installed $APP_DST"

if pgrep -xq "$PROCESS_NAME"; then
  echo "Note: $PROCESS_NAME is currently running. Quit and relaunch it to use the new build."
fi
