#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_NAME="ClothTrainerStandalone"
APP_DISPLAY_NAME="Neural Cloth Trainer"
APP_BUNDLE_NAME="Neural Cloth Trainer"
BUNDLE_ID="dev.indietools.NeuralClothTrainer"
MIN_SYSTEM_VERSION="26.0"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_ROOT="${CLOTH_TRAINER_DIST_DIR:-$ROOT_DIR/dist}"
if [[ "$DIST_ROOT" != /* ]]; then
  DIST_ROOT="$ROOT_DIR/$DIST_ROOT"
fi
SAFE_APP_NAME="${APP_NAME//[^A-Za-z0-9_.-]/_}"
SCRATCH_BASE="${CLOTH_TRAINER_SWIFTPM_SCRATCH_DIR:-/private/tmp/neural_cloth_trainer_swiftpm}"
SCRATCH_DIR="$SCRATCH_BASE/$SAFE_APP_NAME"
SWIFTPM_HOME="${CLOTH_TRAINER_SWIFTPM_HOME:-$SCRATCH_BASE/home}"
SWIFTPM_CACHE_DIR="${CLOTH_TRAINER_SWIFTPM_CACHE_DIR:-$SCRATCH_BASE/cache}"
SWIFTPM_CONFIG_DIR="${CLOTH_TRAINER_SWIFTPM_CONFIG_DIR:-$SCRATCH_BASE/configuration}"
SWIFTPM_SECURITY_DIR="${CLOTH_TRAINER_SWIFTPM_SECURITY_DIR:-$SCRATCH_BASE/security}"
MODULE_CACHE_DIR="${CLOTH_TRAINER_SWIFTPM_MODULE_CACHE_DIR:-$SCRATCH_BASE/clang-module-cache}"
BUILD_JOBS="${CLOTH_TRAINER_SWIFT_BUILD_JOBS:-1}"
SIGNED_APP_BUNDLE="${CLOTH_TRAINER_SIGNED_APP_BUNDLE:-$SCRATCH_BASE/signed/$APP_BUNDLE_NAME.app}"
APP_BUNDLE="$DIST_ROOT/$APP_BUNDLE_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_RESOURCES="$APP_CONTENTS/Resources"
APP_BINARY="$APP_MACOS/$APP_NAME"
INFO_PLIST="$APP_CONTENTS/Info.plist"
ICON_SOURCE="$ROOT_DIR/Resources/AppIcons/$APP_NAME.icns"
SWIFTPM_PATH_ARGS=(
  --cache-path "$SWIFTPM_CACHE_DIR"
  --config-path "$SWIFTPM_CONFIG_DIR"
  --security-path "$SWIFTPM_SECURITY_DIR"
)

usage() {
  echo "usage: $0 [run|--build-only|--debug|--logs|--telemetry|--verify]" >&2
}

build_app() {
  mkdir -p "$SCRATCH_DIR" "$DIST_ROOT" "$SWIFTPM_HOME/.cache/clang" \
    "$SWIFTPM_CACHE_DIR" "$SWIFTPM_CONFIG_DIR" "$SWIFTPM_SECURITY_DIR" "$MODULE_CACHE_DIR"

  echo "Building $APP_NAME from $ROOT_DIR"
  echo "SwiftPM scratch: $SCRATCH_DIR"
  (
    cd "$ROOT_DIR"
    run_swiftpm swift build "${SWIFTPM_PATH_ARGS[@]}" --disable-sandbox --product "$APP_NAME" --jobs "$BUILD_JOBS" --scratch-path "$SCRATCH_DIR"
  )

  local build_dir
  build_dir="$(cd "$ROOT_DIR" && run_swiftpm swift build "${SWIFTPM_PATH_ARGS[@]}" --disable-sandbox --product "$APP_NAME" --jobs "$BUILD_JOBS" --scratch-path "$SCRATCH_DIR" --show-bin-path)"
  local built_binary="$build_dir/$APP_NAME"
  if [[ ! -x "$built_binary" ]]; then
    echo "built product not found or not executable: $built_binary" >&2
    exit 1
  fi

  rm -rf "$APP_BUNDLE"
  mkdir -p "$APP_MACOS" "$APP_RESOURCES"
  cp "$built_binary" "$APP_BINARY"
  chmod +x "$APP_BINARY"

  if [[ -f "$ICON_SOURCE" ]]; then
    cp "$ICON_SOURCE" "$APP_RESOURCES/AppIcon.icns"
  fi

  cat > "$INFO_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIconFile</key>
  <string>AppIcon.icns</string>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleName</key>
  <string>$APP_DISPLAY_NAME</string>
  <key>CFBundleDisplayName</key>
  <string>$APP_DISPLAY_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.developer-tools</string>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
PLIST

  rm -rf "$SIGNED_APP_BUNDLE"
  mkdir -p "$(dirname "$SIGNED_APP_BUNDLE")"
  ditto --norsrc "$APP_BUNDLE" "$SIGNED_APP_BUNDLE"
  xattr -cr "$SIGNED_APP_BUNDLE" 2>/dev/null || true
  codesign --force --sign - "$SIGNED_APP_BUNDLE"
  codesign --verify --deep --strict "$SIGNED_APP_BUNDLE"
  rm -rf "$APP_BUNDLE"
  ditto --norsrc "$SIGNED_APP_BUNDLE" "$APP_BUNDLE"
  export CLOTH_TRAINER_APP_BUNDLE="$APP_BUNDLE"
  verify_bundle "$CLOTH_TRAINER_APP_BUNDLE"
}

run_swiftpm() {
  HOME="$SWIFTPM_HOME" \
  XDG_CACHE_HOME="$SWIFTPM_HOME/.cache" \
  CLANG_MODULE_CACHE_PATH="$MODULE_CACHE_DIR" \
  "$@"
}

verify_bundle() {
  local bundle="$1"
  local plist="$bundle/Contents/Info.plist"
  local binary="$bundle/Contents/MacOS/$APP_NAME"
  [[ -d "$bundle" ]] || { echo "missing app bundle: $bundle" >&2; exit 1; }
  [[ -x "$binary" ]] || { echo "missing executable: $binary" >&2; exit 1; }
  plutil -lint "$plist" >/dev/null
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist")" == "$BUNDLE_ID" ]] || {
    echo "CFBundleIdentifier mismatch in $plist" >&2
    exit 1
  }
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$plist")" == "$APP_DISPLAY_NAME" ]] || {
    echo "CFBundleDisplayName mismatch in $plist" >&2
    exit 1
  }
  [[ -s "$bundle/Contents/Resources/AppIcon.icns" ]] || {
    echo "missing app icon in $bundle" >&2
    exit 1
  }
}

stop_existing() {
  pkill -x "$APP_NAME" >/dev/null 2>&1 || true
}

open_app() {
  /usr/bin/open -n "$CLOTH_TRAINER_APP_BUNDLE"
}

case "$MODE" in
  --build-only|build-only)
    build_app
    printf 'Built %s\n' "$CLOTH_TRAINER_APP_BUNDLE"
    ;;
  run)
    stop_existing
    build_app
    open_app
    ;;
  --debug|debug)
    stop_existing
    build_app
    lldb -- "$CLOTH_TRAINER_APP_BUNDLE/Contents/MacOS/$APP_NAME"
    ;;
  --logs|logs)
    stop_existing
    build_app
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
    ;;
  --telemetry|telemetry)
    stop_existing
    build_app
    open_app
    /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  --verify|verify)
    stop_existing
    build_app
    open_app
    sleep 1
    pgrep -x "$APP_NAME" >/dev/null 2>&1 || {
      echo "warning: unable to confirm $APP_NAME with pgrep; launch command completed" >&2
    }
    ;;
  *)
    usage
    exit 2
    ;;
esac
