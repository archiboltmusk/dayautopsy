#!/usr/bin/env bash
set -euo pipefail

APP_NAME="DayAutopsy"
EXEC_NAME="DayAutopsyMac"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
DIST_DIR="${PKG_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
DMG_PATH="${DIST_DIR}/${APP_NAME}.dmg"
PLIST_PATH="${PKG_DIR}/Packaging/Info.plist"
CODESIGN_IDENTITY="${CODESIGN_IDENTITY:--}"

echo "==> Building ${EXEC_NAME} (release)..."
cd "${PKG_DIR}"
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/${EXEC_NAME}"
if [[ ! -f "${BIN_PATH}" ]]; then
  echo "error: built binary not found at ${BIN_PATH}" >&2
  exit 1
fi

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}" "${DMG_PATH}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources"
cp "${BIN_PATH}" "${APP_BUNDLE}/Contents/MacOS/${EXEC_NAME}"
chmod +x "${APP_BUNDLE}/Contents/MacOS/${EXEC_NAME}"
cp "${PLIST_PATH}" "${APP_BUNDLE}/Contents/Info.plist"

echo "==> Signing ${APP_BUNDLE} with identity '${CODESIGN_IDENTITY}'..."
if [[ "${CODESIGN_IDENTITY}" == "-" ]]; then
  codesign --force --deep --sign - "${APP_BUNDLE}"
else
  codesign --force --deep --options runtime --timestamp --sign "${CODESIGN_IDENTITY}" "${APP_BUNDLE}"
fi

echo "==> Creating DMG at ${DMG_PATH}..."
STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "${STAGE_DIR}"' EXIT
cp -R "${APP_BUNDLE}" "${STAGE_DIR}/"
ln -s /Applications "${STAGE_DIR}/Applications"
hdiutil create -volname "${APP_NAME}" -srcfolder "${STAGE_DIR}" -ov -format UDZO "${DMG_PATH}"

if [[ "${CODESIGN_IDENTITY}" != "-" && -n "${NOTARY_PROFILE:-}" ]]; then
  echo "==> Notarizing ${DMG_PATH} (profile: ${NOTARY_PROFILE})..."
  xcrun notarytool submit "${DMG_PATH}" --keychain-profile "${NOTARY_PROFILE}" --wait
  xcrun stapler staple "${DMG_PATH}"
  echo "==> Notarized and stapled ${DMG_PATH}"
fi

echo "==> Done!"
echo "    App: ${APP_BUNDLE}"
echo "    DMG: ${DMG_PATH}"
if [[ "${CODESIGN_IDENTITY}" == "-" ]]; then
  echo "    Note: Ad-hoc signed. For notarized distribution, set CODESIGN_IDENTITY='Developer ID Application: ...' and NOTARY_PROFILE='<profile>'."
fi
