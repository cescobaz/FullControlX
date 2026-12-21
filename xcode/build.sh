#!/bin/bash
# Builds the FullControlX Mac app from the command line, without opening Xcode.
#
#   xcode/build.sh app [--run]   Debug .app, signed like Xcode does (Automatic,
#                                your "Apple Development" cert). --run starts it
#                                with its logs in this terminal.
#   xcode/build.sh dmg           Release .app signed with "Developer ID
#                                Application", in a .dmg, notarized and stapled
#                                when notary credentials are set (see below).
#
# Output goes to xcode/build/:
#   app: xcode/build/Debug/FullControlX.app
#   dmg: xcode/build/FullControlX-<version>.dmg (version from ../build.zig.zon)
#
# Needs Xcode, plus Zig, Node.js and pnpm on the PATH or in /opt/homebrew/bin
# (the Xcode build phase builds FullControlX-web).
#
# Environment:
#   SIGN_IDENTITY   Code signing identity. "-" signs ad hoc (no cert needed,
#                   no notarization). Default: Xcode's choice for app,
#                   "Developer ID Application" for dmg.
#   TEAM_ID         Apple team id (default 8EUCAB52AK, from the project).
#   BUILD_NUMBER    CFBundleVersion (default 1).
#   Notarization (dmg only), one of:
#     NOTARY_PROFILE                 a profile saved once with
#                                    `xcrun notarytool store-credentials`
#     NOTARY_KEY_PATH, NOTARY_KEY_ID, NOTARY_ISSUER
#                                    an App Store Connect API key (.p8)
#   With neither, the dmg is signed but not notarized.
set -euo pipefail

usage() { sed -n '2,29p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

MODE="${1:-}"
[ -n "$MODE" ] || usage 1
case "$MODE" in -h|--help) usage ;; esac
shift
RUN=0
for arg in "$@"; do
  case "$arg" in
    --run) RUN=1 ;;
    -h|--help) usage ;;
    *) echo "unknown option: $arg" >&2; usage 1 ;;
  esac
done

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
OUT="$HERE/build"
TEAM_ID="${TEAM_ID:-8EUCAB52AK}"
VERSION="$(sed -n 's/^ *\.version = "\(.*\)",/\1/p' "$ROOT/build.zig.zon" | head -1)"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

export PATH="/opt/homebrew/bin:$PATH"
for tool in xcodebuild zig node pnpm; do
  command -v "$tool" >/dev/null || { echo "missing: $tool" >&2; exit 1; }
done

# xcodebuild with the paths and version this script owns.
xcbuild() {
  local config="$1"; shift
  xcodebuild \
    -project "$HERE/FullControlX.xcodeproj" \
    -target FullControlX \
    -configuration "$config" \
    SYMROOT="$OUT" \
    OBJROOT="$OUT/obj" \
    MARKETING_VERSION="$VERSION" \
    CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
    "$@" \
    build
}

build_app() {
  local args=()
  if [ -n "${SIGN_IDENTITY:-}" ]; then
    args=(CODE_SIGN_STYLE=Manual "CODE_SIGN_IDENTITY=$SIGN_IDENTITY")
    [ "$SIGN_IDENTITY" = "-" ] && args+=(DEVELOPMENT_TEAM=)
  fi
  # ${a[@]+...}: bash 3.2 (macOS) calls an empty array unbound under set -u.
  xcbuild Debug ${args[@]+"${args[@]}"}
  local app="$OUT/Debug/FullControlX.app"
  echo
  echo "Built $app"
  if [ "$RUN" = 1 ]; then
    # Run the executable itself, not `open`, so the logs show here.
    exec "$app/Contents/MacOS/FullControlX"
  fi
}

notarize() {
  local file="$1"
  local auth=()
  if [ -n "${NOTARY_PROFILE:-}" ]; then
    auth=(--keychain-profile "$NOTARY_PROFILE")
  elif [ -n "${NOTARY_KEY_PATH:-}" ] && [ -n "${NOTARY_KEY_ID:-}" ] && [ -n "${NOTARY_ISSUER:-}" ]; then
    auth=(--key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER")
  else
    echo "No notary credentials: $file is signed but NOT notarized." >&2
    return 0
  fi
  echo "Notarizing $file (takes a few minutes)..."
  local result
  result="$(xcrun notarytool submit "$file" "${auth[@]}" --wait --output-format json)" || true
  echo "$result"
  local id status
  id="$(echo "$result" | plutil -extract id raw -o - -)"
  status="$(echo "$result" | plutil -extract status raw -o - -)"
  if [ "$status" != "Accepted" ]; then
    echo "Notarization $status. Apple's log:" >&2
    xcrun notarytool log "$id" "${auth[@]}" >&2 || true
    exit 1
  fi
  xcrun stapler staple "$file"
  spctl --assess --type open --context context:primary-signature --verbose "$file"
}

build_dmg() {
  local identity="${SIGN_IDENTITY:-Developer ID Application}"
  local args=(CODE_SIGN_STYLE=Manual "CODE_SIGN_IDENTITY=$identity")
  if [ "$identity" = "-" ]; then
    args+=(DEVELOPMENT_TEAM=)
  else
    args+=("DEVELOPMENT_TEAM=$TEAM_ID" "OTHER_CODE_SIGN_FLAGS=--timestamp")
  fi
  rm -rf "$OUT/Release"
  xcbuild Release "${args[@]}"

  local app="$OUT/Release/FullControlX.app"
  codesign --verify --deep --strict --verbose=2 "$app"

  # The dmg: the app and a link to /Applications to drag it onto.
  local stage="$OUT/dmg"
  local dmg="$OUT/FullControlX-$VERSION.dmg"
  rm -rf "$stage" "$dmg"
  mkdir -p "$stage"
  cp -R "$app" "$stage/"
  ln -s /Applications "$stage/Applications"
  hdiutil create -volname "FullControlX" -srcfolder "$stage" -ov -format UDZO "$dmg"
  rm -rf "$stage"

  if [ "$identity" = "-" ]; then
    echo "Ad hoc build: dmg not signed, not notarized."
  else
    codesign --force --timestamp --sign "$identity" "$dmg"
    notarize "$dmg"
  fi
  echo
  echo "Built $dmg"
}

case "$MODE" in
  app) build_app ;;
  dmg) build_dmg ;;
  -h|--help) usage ;;
  *) echo "unknown mode: $MODE" >&2; usage 1 ;;
esac
