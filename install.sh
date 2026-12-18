#!/usr/bin/env bash
set -euo pipefail

APP_NAME="AntigravityQuotaBar"
BUNDLE_ID="com.local.antigravity-quota-bar"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="${SCRIPT_DIR}/build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
INSTALL_DIR="${HOME}/Applications"
INSTALLED_APP="${INSTALL_DIR}/${APP_NAME}.app"
LAUNCH_AGENTS_DIR="${HOME}/Library/LaunchAgents"
PLIST_PATH="${LAUNCH_AGENTS_DIR}/${BUNDLE_ID}.plist"
USER_UID="$(id -u)"

echo "==> Checking prerequisites..."
if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: ${APP_NAME} is for macOS only." >&2
  exit 1
fi

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Error: swiftc not found. Please install Xcode Command Line Tools:" >&2
  echo "  xcode-select --install" >&2
  exit 1
fi

if ! command -v agy >/dev/null 2>&1 && [[ ! -x "${HOME}/.local/bin/agy" ]]; then
  echo "Warning: Official Antigravity CLI ('agy') was not found."
  echo "Install it first so quota data can be queried:"
  echo "  curl -fsSL https://antigravity.google/cli/install.sh | bash"
  echo ""
fi

echo "==> Compiling ${APP_NAME}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
cp "${SCRIPT_DIR}/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"

swiftc -O -swift-version 5 \
  -framework AppKit \
  -framework Foundation \
  "${SCRIPT_DIR}/main.swift" \
  -o "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

echo "==> Ad-hoc signing app bundle..."
codesign --force --deep --sign - "${APP_BUNDLE}" >/dev/null

echo "==> Installing to ${INSTALLED_APP}..."
mkdir -p "${INSTALL_DIR}" "${LAUNCH_AGENTS_DIR}"
rm -rf "${INSTALLED_APP}"
cp -R "${APP_BUNDLE}" "${INSTALLED_APP}"

echo "==> Configuring LaunchAgent (auto-starts on login, shows/hides with Antigravity)..."
cat > "${PLIST_PATH}" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${BUNDLE_ID}</string>
    <key>ProgramArguments</key>
    <array>
        <string>${INSTALLED_APP}/Contents/MacOS/${APP_NAME}</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <false/>
    <key>StandardErrorPath</key>
    <string>/tmp/antigravity-quota-bar.err.log</string>
</dict>
</plist>
EOF

echo "==> Starting ${APP_NAME}..."
launchctl bootout "gui/${USER_UID}" "${PLIST_PATH}" 2>/dev/null || true
launchctl bootstrap "gui/${USER_UID}" "${PLIST_PATH}"

echo ""
echo "Installed successfully!"
echo "  App:         ${INSTALLED_APP}"
echo "  LaunchAgent: ${PLIST_PATH}"
echo "Open Antigravity Desktop and look at your macOS menu bar."
