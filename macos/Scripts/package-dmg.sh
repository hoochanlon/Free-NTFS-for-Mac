#!/bin/bash
set -euo pipefail

MACOS_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT_ROOT="$(cd "$MACOS_ROOT/.." && pwd)"
cd "$PROJECT_ROOT"

source "$MACOS_ROOT/Scripts/package-options.sh"
SIGNING_IDENTITY="${DEVELOPER_ID_APPLICATION:-}"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"
NOTARIZE="${NOTARIZE:-0}"
ASSET_DIR="$PROJECT_ROOT/dmg-assets"
DMG_README="安裝前必讀（README）.md"
DMG_COMMAND="提示損壞？點我.command"
DIST_DIR="$PROJECT_ROOT/dist"
if [[ ! -d "$ASSET_DIR" ]]; then
  echo "DMG assets directory not found: $ASSET_DIR" >&2
  exit 1
fi

resolve_dmg_wallpaper() {
  local package="$1" key variable background wallpaper
  local white="macOS 極簡白色桌布.webp" anthem="心欲吶喊.jpg"
  if [[ "$package" == "Nigate-Lite" ]]; then
    key=DMGBackgroundLite
    variable=DMG_BACKGROUND_LITE
    background="$anthem"
  else
    key=DMGBackgroundFull
    variable=DMG_BACKGROUND_FULL
    background="$white"
  fi

  # 环境变量优先于 plist；同一来源中，分版配置优先于旧的统一配置。
  if [[ -n "${!variable+x}" ]]; then
    background="${!variable}"
  elif [[ -n "${DMG_BACKGROUND+x}" ]]; then
    background="$DMG_BACKGROUND"
  else
    for key in "$key" DMGBackground; do
      if plutil -type "$key" "$MACOS_ROOT/BuildConfig.plist" >/dev/null 2>&1; then
        background="$(plutil -extract "$key" raw -expect string -o - "$MACOS_ROOT/BuildConfig.plist")" || return 2
        break
      fi
    done
  fi

  case "$background" in
    "$white"|"$anthem") ;;
    *)
      printf '%s 的 DMG 背景只能为 %s 或 %s，当前为「%s」。\n' "$package" "$white" "$anthem" "$background" >&2
      return 2
      ;;
  esac

  # 优先用 DMG 专用壁纸；未单独放置时复用仓库里同名的原图。
  wallpaper="$ASSET_DIR/$background"
  if [[ ! -f "$wallpaper" ]]; then
    wallpaper="$PROJECT_ROOT/assets/wallpapers/$background"
  fi
  if [[ ! -f "$wallpaper" ]]; then
    printf '在 dmg-assets 和 assets/wallpapers 中均未找到 %s 的 DMG 背景：%s\n' "$package" "$background" >&2
    return 1
  fi
  printf '%s\n' "$wallpaper"
}

# 只校验本次要打包的版本，避免构建完成后才发现壁纸配置有误。
DMG_WALLPAPERS=()
for i in "${!PACKAGE_NAMES[@]}"; do
  DMG_WALLPAPERS[$i]="$(resolve_dmg_wallpaper "${PACKAGE_NAMES[$i]}")"
done

for command in diskutil osascript swift; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "$command is required to create a styled DMG." >&2
    exit 1
  fi
done

# 按能力选择后端；新后端运行失败时直接报错，不以旧命令掩盖错误。
IMAGE_BACKEND=hdiutil
if diskutil image create from --help >/dev/null 2>&1 && \
   diskutil image attach --help >/dev/null 2>&1; then
  IMAGE_BACKEND=diskutil
elif ! command -v hdiutil >/dev/null 2>&1; then
  echo "hdiutil is required on macOS versions without diskutil image support." >&2
  exit 1
fi

if [[ "$NOTARIZE" == "1" && ( -z "$SIGNING_IDENTITY" || -z "$NOTARY_PROFILE" ) ]]; then
  echo "NOTARIZE=1 requires DEVELOPER_ID_APPLICATION and NOTARY_PROFILE." >&2
  exit 1
fi

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$MACOS_ROOT/Info.plist")"
# DMG 单独提交公证，两版共用一次主应用构建。
NOTARIZE=0 "$MACOS_ROOT/Scripts/build.sh" "$@"

# Finder 窗口比背景图高 60 点，给标题栏和底栏留出空间。
WINDOW_WIDTH=608
WINDOW_HEIGHT=460
LEFT_COLUMN_X=112
RIGHT_COLUMN_X=$((WINDOW_WIDTH - LEFT_COLUMN_X))
TOP_ROW_Y=78
BOTTOM_ROW_Y=288
WINDOW_X=120
WINDOW_Y=120

detach_image() {
  if [[ -z "$MOUNT_DEVICE" ]]; then
    return 0
  fi
  if [[ "$IMAGE_BACKEND" == "diskutil" ]]; then
    diskutil eject "$MOUNT_DEVICE" >/dev/null 2>&1 || {
      diskutil unmountDisk force "$MOUNT_DEVICE" >/dev/null &&
        diskutil eject "$MOUNT_DEVICE" >/dev/null
    }
  else
    hdiutil detach "$MOUNT_DEVICE" >/dev/null 2>&1 ||
      hdiutil detach -force "$MOUNT_DEVICE" >/dev/null
  fi
}

cleanup() {
  if ! detach_image; then
    echo "Unable to eject $MOUNT_DEVICE; staging files preserved at $STAGING_ROOT" >&2
    return
  fi
  rm -rf "$STAGING_ROOT"
}

# 每个镜像在独立子 Shell 内挂载和清理，失败时只清理本次工作目录。
package_dmg() (
  local PACKAGE_NAME="$1" DMG_WALLPAPER="$2"
  APP="$DIST_DIR/$PACKAGE_NAME.app"
  STAGING_ROOT="$(mktemp -d "$PROJECT_ROOT/.dmg-staging.XXXXXX")"
  STAGING_DIR="$STAGING_ROOT/$PACKAGE_NAME"
  DMG_PATH="$DIST_DIR/$PACKAGE_NAME-${VERSION}.dmg"
  RW_DMG_PATH="$STAGING_ROOT/$PACKAGE_NAME-${VERSION}-rw.dmg"
  VOLUME_NAME="${DMG_VOLUME_NAME:-${PACKAGE_NAME//-/ } ${VERSION}}"
  BACKGROUND_IMAGE="$STAGING_DIR/.background/dmg-background.png"
  MOUNT_POINT=""
  MOUNT_DEVICE=""
  trap cleanup EXIT

  mkdir -p "$STAGING_DIR/.background" "$DIST_DIR"
  cp -R "$APP" "$STAGING_DIR/$PACKAGE_NAME.app"
  # 只复制需要在 Finder 显示的文件，原始壁纸和箭头不进入镜像。
  cp "$ASSET_DIR/$DMG_README" "$ASSET_DIR/$DMG_COMMAND" "$STAGING_DIR/"
  if [[ "$PACKAGE_NAME" == "Nigate-Lite" ]]; then
    # 只改 Lite 暂存副本，源资产和正式版保持不变。
    sed -i '' "s/Nigate\\.app/${PACKAGE_NAME}.app/g" \
      "$STAGING_DIR/$DMG_COMMAND" "$STAGING_DIR/$DMG_README"
  fi

  FSKIT_EXTENSION="$STAGING_DIR/$PACKAGE_NAME.app/Contents/Extensions/NigateFSKitExtension.appex"
  if [[ "${FSKIT_RESTRICTED_ENTITLEMENTS:-0}" == "1" ]]; then
    if [[ ! -x "$FSKIT_EXTENSION/Contents/MacOS/NigateFSKitExtension" ]]; then
      echo "Missing FSKit extension executable in staged app: $FSKIT_EXTENSION" >&2
      exit 1
    fi
  elif [[ -e "$FSKIT_EXTENSION" ]]; then
    echo "Unexpected FSKit extension in default DMG: $FSKIT_EXTENSION" >&2
    exit 1
  fi

  # Finder only accepts a background picture from the mounted, writable image.
  swift "$MACOS_ROOT/Scripts/generate-dmg-background.swift" \
    "$DMG_WALLPAPER" "$ASSET_DIR/dmg-background.svg" "$BACKGROUND_IMAGE" \
    "$LEFT_COLUMN_X" "$RIGHT_COLUMN_X" "$TOP_ROW_Y" "$BOTTOM_ROW_Y"
  ln -s /Applications "$STAGING_DIR/Applications"

  rm -f "$DMG_PATH"
  if [[ "$IMAGE_BACKEND" == "diskutil" ]]; then
    diskutil image create from --format RAW --volumeName "$VOLUME_NAME" \
      "$STAGING_DIR" "$RW_DMG_PATH"
  else
    hdiutil create \
      -volname "$VOLUME_NAME" \
      -srcfolder "$STAGING_DIR" \
      -ov \
      -format UDRW \
      "$RW_DMG_PATH"
  fi

  # 不要 nobrowse：Finder 必须能看到卷，才能保存安装窗口布局。
  if [[ "$IMAGE_BACKEND" == "diskutil" ]]; then
    ATTACH_OUTPUT="$(diskutil image attach "$RW_DMG_PATH")"
  else
    ATTACH_OUTPUT="$(hdiutil attach -noverify -noautoopen -readwrite "$RW_DMG_PATH")"
  fi
  # 两个后端均输出制表符分隔的设备、类型、挂载点；只卸载本次返回的设备。
  MOUNT_DEVICE="$(printf '%s\n' "$ATTACH_OUTPUT" | awk '/^\/dev\//{print $1; exit}')"
  MOUNT_POINT="$(printf '%s\n' "$ATTACH_OUTPUT" | awk -F '\t' '/\/Volumes\//{print $NF; exit}')"
  MOUNT_POINT="${MOUNT_POINT%"${MOUNT_POINT##*[![:space:]]}"}"
  if [[ -z "$MOUNT_DEVICE" || -z "$MOUNT_POINT" ]]; then
    printf 'Unable to identify attached DMG device or mount point:\n%s\n' "$ATTACH_OUTPUT" >&2
    exit 1
  fi

  for _ in $(seq 1 50); do
    if [[ -d "$MOUNT_POINT/$PACKAGE_NAME.app" ]]; then
      break
    fi
    sleep 0.1
  done

  if [[ ! -d "$MOUNT_POINT/$PACKAGE_NAME.app" ]]; then
    echo "Unable to find mounted DMG volume: $MOUNT_POINT" >&2
    exit 1
  fi

  WINDOW_RIGHT=$((WINDOW_X + WINDOW_WIDTH))
  WINDOW_BOTTOM=$((WINDOW_Y + WINDOW_HEIGHT))

  style_dmg_window() {
    osascript <<APPLESCRIPT
set mountAlias to POSIX file "$MOUNT_POINT" as alias
set backgroundAlias to POSIX file "$MOUNT_POINT/.background/dmg-background.png" as alias
tell application "Finder"
  reopen
  activate
  open mountAlias
  delay 1
  set win to container window of mountAlias
  tell win
    set current view to icon view
    set toolbar visible to false
    set sidebar width to 0
    set statusbar visible to true
    set bounds to {$WINDOW_X, $WINDOW_Y, $WINDOW_RIGHT, $WINDOW_BOTTOM}
  end tell
  set opts to the icon view options of win
  tell opts
    set icon size to 96
    set text size to 12
    set arrangement to not arranged
  end tell
  set background picture of opts to backgroundAlias
  set position of item "$PACKAGE_NAME.app" of mountAlias to {$LEFT_COLUMN_X, $TOP_ROW_Y}
  set position of item "Applications" of mountAlias to {$RIGHT_COLUMN_X, $TOP_ROW_Y}
  set position of item "$DMG_README" of mountAlias to {$LEFT_COLUMN_X, $BOTTOM_ROW_Y}
  set position of item "$DMG_COMMAND" of mountAlias to {$RIGHT_COLUMN_X, $BOTTOM_ROW_Y}
  close win
  delay 0.4
  open mountAlias
  delay 2
  set win to container window of mountAlias
  set bounds of win to {$WINDOW_X, $WINDOW_Y, $WINDOW_RIGHT, $WINDOW_BOTTOM}
  close win
end tell
APPLESCRIPT
  }

  styled=0
  for attempt in 1 2 3 4 5 6; do
    if style_dmg_window; then
      styled=1
      break
    fi
    echo "Finder not ready for DMG styling (attempt $attempt), retrying..." >&2
    sleep 1
  done
  if [[ "$styled" -ne 1 ]]; then
    echo "Finder could not style the DMG window for volume: $VOLUME_NAME" >&2
    exit 1
  fi

  sync
  sleep 1
  detach_image
  MOUNT_POINT=""
  MOUNT_DEVICE=""
  if [[ "$IMAGE_BACKEND" == "diskutil" ]]; then
    diskutil image create from --format UDZO "$RW_DMG_PATH" "$DMG_PATH"
  else
    hdiutil convert "$RW_DMG_PATH" \
      -format UDZO \
      -imagekey zlib-level=9 \
      -ov \
      -o "$DMG_PATH" >/dev/null
  fi

  if [[ "$NOTARIZE" == "1" ]]; then
    xcrun notarytool submit "$DMG_PATH" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG_PATH"
    xcrun stapler validate "$DMG_PATH"
  fi

  echo "Built $DMG_PATH"
)

for i in "${!PACKAGE_NAMES[@]}"; do
  package_dmg "${PACKAGE_NAMES[$i]}" "${DMG_WALLPAPERS[$i]}"
done
