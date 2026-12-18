#!/usr/bin/env bash
set -euo pipefail

APP_NAME="AntigravityQuotaBar"
BUNDLE_ID="com.local.antigravity-quota-bar"
INSTALLED_APP="${HOME}/Applications/${APP_NAME}.app"
PLIST_PATH="${HOME}/Library/LaunchAgents/${BUNDLE_ID}.plist"
USER_UID="$(id -u)"

echo "==> Stopping ${APP_NAME}..."
launchctl bootout "gui/${USER_UID}" "${PLIST_PATH}" 2>/dev/null || true
pkill -x "${APP_NAME}" 2>/dev/null || true

echo "==> Removing files..."
rm -f "${PLIST_PATH}"
rm -rf "${INSTALLED_APP}"
rm -f /tmp/antigravity-quota-bar.err.log

echo "Uninstalled ${APP_NAME}."
