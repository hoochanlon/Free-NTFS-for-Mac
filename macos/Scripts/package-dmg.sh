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
    wallpaper="$PROJECT_ROOT/web/assets/wallpapers/$background"
  fi
  if [[ ! -f "$wallpaper" ]]; then
    printf '在 dmg-assets 和 web/assets/wallpapers 中均未找到 %s 的 DMG 背景：%s\n' "$package" "$background" >&2
    return 1
  fi
  printf '%s\n' "$wallpaper"
}

# 只校验本次要打包的版本，避免构建完成后才发现缺少素材。
DMG_WALLPAPERS=()
DMG_VOLUME_ICONS=()
for i in "${!PACKAGE_NAMES[@]}"; do
  DMG_WALLPAPERS[$i]="$(resolve_dmg_wallpaper "${PACKAGE_NAMES[$i]}")"
  DMG_VOLUME_ICONS[$i]="$MACOS_ROOT/Resources/DMG/${PACKAGE_NAMES[$i]}-VolumeIcon.svg"
  if [[ ! -f "${DMG_VOLUME_ICONS[$i]}" ]]; then
    echo "Missing DMG volume icon: ${DMG_VOLUME_ICONS[$i]}" >&2
    exit 1
  fi
done

for command in diskutil clang swift iconutil xcrun; do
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

# Finder 初始窗口比 608 × 400 安装区高 60 点；外延壁纸不参与图标定位。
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
  local PACKAGE_NAME="$1" DMG_WALLPAPER="$2" VOLUME_ICON="$3"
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

  # 从同一份 SVG 生成卷图标和隐藏的目录图标，图标集留在镜像外。
  local VOLUME_ICONSET="$STAGING_ROOT/VolumeIcon.iconset"
  swift "$MACOS_ROOT/Scripts/generate-dmg-icon.swift" "$VOLUME_ICON" "$VOLUME_ICONSET" "$STAGING_DIR"
  iconutil -c icns -o "$STAGING_DIR/.VolumeIcon.icns" "$VOLUME_ICONSET"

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

  # 背景生成和图标布局使用同一组坐标。
  swift "$MACOS_ROOT/Scripts/generate-dmg-background.swift" \
    "$DMG_WALLPAPER" "$ASSET_DIR/dmg-background.svg" "$BACKGROUND_IMAGE" \
    "$LEFT_COLUMN_X" "$RIGHT_COLUMN_X" "$TOP_ROW_Y" "$BOTTOM_ROW_Y"
  ln -s /Applications "$STAGING_DIR/Applications"

  clang -fobjc-arc -framework Foundation -framework CoreServices \
    "$MACOS_ROOT/Scripts/generate-dmg-layout.m" -o "$STAGING_ROOT/generate-dmg-layout"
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

  # 只在不可浏览的临时卷上写入布局，不让 Finder 显示卷或打开窗口。
  if [[ "$IMAGE_BACKEND" == "diskutil" ]]; then
    ATTACH_OUTPUT="$(diskutil image attach --nobrowse "$RW_DMG_PATH")"
  else
    ATTACH_OUTPUT="$(hdiutil attach -nobrowse -noverify -noautoopen -readwrite "$RW_DMG_PATH")"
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

  # 检查制镜时是否保留了目录图标的资源分支（Icon 后是回车符）。
  local FOLDER_ICON="$MOUNT_POINT/"$'Icon\r'
  if [[ ! -s "$MOUNT_POINT/.VolumeIcon.icns" || ! -s "$FOLDER_ICON/..namedfork/rsrc" ]]; then
    echo "Missing volume or folder icon in mounted DMG: $MOUNT_POINT" >&2
    exit 1
  fi
  xcrun SetFile -a V "$FOLDER_ICON"
  xcrun SetFile -a C "$MOUNT_POINT"

  # 背景别名必须指向实际卷内的文件，而不是构建机上的暂存目录。
  "$STAGING_ROOT/generate-dmg-layout" "$MOUNT_POINT" \
    "$PACKAGE_NAME.app" "$DMG_README" "$DMG_COMMAND" \
    "$WINDOW_X" "$WINDOW_Y" "$WINDOW_WIDTH" "$WINDOW_HEIGHT" \
    "$LEFT_COLUMN_X" "$RIGHT_COLUMN_X" "$TOP_ROW_Y" "$BOTTOM_ROW_Y"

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

  # 签名绑定最终镜像（含可选的公证票据），不能沿用上次同名打包留下的签名。
  rm -f "$DMG_PATH.sig"
  if [[ -n "$UPDATE_PUBLIC_KEY" ]]; then
    swift "$MACOS_ROOT/Scripts/sign-update.swift" sign "$DMG_PATH" "$UPDATE_PUBLIC_KEY"
    echo "Built $DMG_PATH.sig"
  fi
  echo "Built $DMG_PATH"
)

for i in "${!PACKAGE_NAMES[@]}"; do
  package_dmg "${PACKAGE_NAMES[$i]}" "${DMG_WALLPAPERS[$i]}" "${DMG_VOLUME_ICONS[$i]}"
done
