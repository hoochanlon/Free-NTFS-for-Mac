#!/bin/bash
set -euo pipefail

MACOS_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT_ROOT="$(cd "$MACOS_ROOT/.." && pwd)"
cd "$PROJECT_ROOT"

source "$MACOS_ROOT/Scripts/package-options.sh"
SIGNING_IDENTITY="${DEVELOPER_ID_APPLICATION:-}"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"
NOTARIZE="${NOTARIZE:-0}"
EXTENSION_PROJECT="$MACOS_ROOT/NigateFSKitExtension.xcodeproj"

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf 'Required command not found: %s\n' "$1" >&2
    exit 1
  fi
}

for command in swift iconutil codesign plutil ditto file rsync diff; do
  require_command "$command"
done

# 只有显式启用 FSKit 才让 Xcode 用已安装的扩展 profile 签名；不自动申请权限。
USE_RESTRICTED_ENTITLEMENTS="${FSKIT_RESTRICTED_ENTITLEMENTS-0}"
case "$USE_RESTRICTED_ENTITLEMENTS" in
  1)
    if [[ -z "$SIGNING_IDENTITY" || "$SIGNING_IDENTITY" == "-" || ! ${DEVELOPMENT_TEAM:-} =~ ^[A-Za-z0-9]{10}$ ||
          -z "${FSKIT_PROVISIONING_PROFILE_SPECIFIER:-}" ]]; then
      printf '%s\n' 'FSKIT_RESTRICTED_ENTITLEMENTS=1 需要非 ad-hoc 的 DEVELOPER_ID_APPLICATION、10 位 DEVELOPMENT_TEAM 和 FSKIT_PROVISIONING_PROFILE_SPECIFIER（已安装的扩展描述文件名称或 UUID）。' >&2
      exit 1
    fi
    require_command xcodebuild
    require_command security
    require_command python3
    if [[ ! -d "$EXTENSION_PROJECT" ]]; then
      printf 'FSKit extension project not found: %s\n' "$EXTENSION_PROJECT" >&2
      exit 1
    fi
    XCODE_BUILD_ROOT="$PROJECT_ROOT/.build/xcode-release-fskit"
    XCODE_SIGNING_SETTINGS=(
      CODE_SIGN_IDENTITY="$SIGNING_IDENTITY"
      DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM"
      FSKIT_PROVISIONING_PROFILE_SPECIFIER="$FSKIT_PROVISIONING_PROFILE_SPECIFIER"
      OTHER_CODE_SIGN_FLAGS=--timestamp
    )
    ;;
  0)
    if [[ -z "$SIGNING_IDENTITY" || "$SIGNING_IDENTITY" == "-" ]]; then
      SIGNING_IDENTITY=""
      printf '%s\n' '本地构建使用 ad-hoc 签名。' >&2
    fi
    printf '%s\n' '默认构建不打包 FSKit 扩展。需要 FSKit 时请配置签名并设置 FSKIT_RESTRICTED_ENTITLEMENTS=1。' >&2
    ;;
  *)
    printf '%s\n' 'FSKIT_RESTRICTED_ENTITLEMENTS 只能为 0 或 1。' >&2
    exit 2
    ;;
esac

# SwiftPM 只负责主应用；FSKit 必须由 ExtensionKit target 生成真实 .appex。
# Explicit opt-in only. Supply an audited standalone ntfs-3g build, never a Homebrew shim.
MOUNT_DRIVER="${NIGATE_SIGNED_NTFS_DRIVER:-}"
if [[ -n "$MOUNT_DRIVER" ]]; then
  if [[ -z "$SIGNING_IDENTITY" || "$SIGNING_IDENTITY" == "-" || ! ${DEVELOPMENT_TEAM:-} =~ ^[A-Z0-9]{10}$ || ! -x "$MOUNT_DRIVER" ]]; then
    printf '%s\n' 'Native authorization requires Developer ID, DEVELOPMENT_TEAM and a signed standalone NTFS driver.' >&2
    exit 1
  fi
  require_command python3
  require_command otool
  MOUNT_REQUIREMENT="anchor apple generic and certificate leaf[subject.OU] = \"$DEVELOPMENT_TEAM\" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and !(entitlement[\"com.apple.security.get-task-allow\"] exists)"
  codesign --verify --strict --all-architectures -R="$MOUNT_REQUIREMENT and identifier \"io.hoochanlon.github.NTFSDriver\"" "$MOUNT_DRIVER"
  # No runtime dependency resolution from the user's prefix, rpaths or relative paths.
  python3 - "$MOUNT_DRIVER" <<'PY'
import subprocess, sys
libs = subprocess.check_output(['otool', '-arch', 'all', '-L', sys.argv[1]], text=True)
for line in libs.splitlines():
    if line.startswith('\t') and (not line.strip().startswith(('/usr/lib/', '/System/Library/')) or '/../' in line):
        sys.exit('Unsafe native driver dependency: ' + line)
PY
  swift build -c release --product NigateMountHelper
fi
swift build -c release --product nigate
BIN_DIR="$(swift build --show-bin-path -c release)"
APP_BINARY="$BIN_DIR/nigate"

APP_SOURCE_PLIST="$MACOS_ROOT/Info.plist"
MARKETING_VERSION="$(plutil -extract CFBundleShortVersionString raw -o - "$APP_SOURCE_PLIST")"
CURRENT_PROJECT_VERSION="$(plutil -extract CFBundleVersion raw -o - "$APP_SOURCE_PLIST")"
if [[ -z "$MARKETING_VERSION" || -z "$CURRENT_PROJECT_VERSION" || "$MARKETING_VERSION" == *'$('* || "$CURRENT_PROJECT_VERSION" == *'$('* ]]; then
  printf 'macos/Info.plist needs concrete CFBundleShortVersionString and CFBundleVersion\n' >&2
  exit 1
fi

if [[ "$USE_RESTRICTED_ENTITLEMENTS" == "1" ]]; then
  XCODE_PRODUCT_DIR="$XCODE_BUILD_ROOT/Build/Products/Release"
  xcodebuild \
    -project "$EXTENSION_PROJECT" \
    -target NigateFSKitExtension \
    -configuration Release \
    -sdk macosx \
    OBJROOT="$XCODE_BUILD_ROOT/Build/Intermediates" \
    SYMROOT="$XCODE_BUILD_ROOT/Build/Products" \
    CONFIGURATION_BUILD_DIR="$XCODE_PRODUCT_DIR" \
    MARKETING_VERSION="$MARKETING_VERSION" \
    CURRENT_PROJECT_VERSION="$CURRENT_PROJECT_VERSION" \
    "${XCODE_SIGNING_SETTINGS[@]}" \
    build
  EXTENSION_PRODUCT="$XCODE_PRODUCT_DIR/NigateFSKitExtension.appex"
fi

validate_macho_executable() {
  local executable="$1"
  local description

  if [[ ! -f "$executable" || ! -x "$executable" ]]; then
    printf 'Executable is missing or not executable: %s\n' "$executable" >&2
    exit 1
  fi
  description="$(file -b "$executable")"
  if [[ "$description" != Mach-O* ]]; then
    printf 'Expected a Mach-O executable at %s, got: %s\n' "$executable" "$description" >&2
    exit 1
  fi
}

validate_plist_value() {
  local plist="$1"
  local key_path="$2"
  local expected="$3"
  local actual

  actual="$(plutil -extract "$key_path" raw -o - "$plist")" || {
    printf 'Missing plist key %s in %s\n' "$key_path" "$plist" >&2
    exit 1
  }
  if [[ "$actual" != "$expected" ]]; then
    printf 'Unexpected plist value %s=%s in %s; expected %s\n' \
      "$key_path" "$actual" "$plist" "$expected" >&2
    exit 1
  fi
}

SIGNING_ARGS=(--force --sign "${SIGNING_IDENTITY:--}")
if [[ -n "$SIGNING_IDENTITY" ]]; then
  SIGNING_ARGS+=(--options runtime --timestamp)
fi

validate_badge_resource() {
  local badge="$1" key="$2" value="$3" enabled_value="$4"
  if [[ ( "$value" == "$enabled_value" && ! -f "$badge" ) || ( "$value" != "$enabled_value" && -e "$badge" ) ]]; then
    printf '图标打包结果与配置不符（%s=%s）：%s\n' "$key" "$value" "$badge" >&2
    exit 1
  fi
}

copy_resources() {
  local source="$BIN_DIR/Nigate_Nigate.bundle"
  local target="$APP/Contents/Resources/Nigate_Nigate.bundle"
  local prefix=""
  # 兼容 SwiftPM 的平铺资源包和带 Contents 的 macOS 资源包。
  if [[ -d "$source/Contents/Resources" ]]; then
    prefix="/Contents/Resources"
  fi
  local resources="$target$prefix"
  local resource_dir="$MACOS_ROOT/Sources/Nigate/Resources"

  # 只从 SwiftPM 资源包复制当前资源目录，避免增量构建残留旧版平铺图标、壁纸及 BuildConfig。
  # Help 始终从源码单独组装，避免已删除的特别篇被 SwiftPM 增量缓存带回。
  local filters=(--exclude='/Contents/_CodeSignature' --exclude="$prefix/Help")
  # 完整版也可用 --lite 启动；Lite 不携带义眼、视频及其封面。
  if [[ "$PACKAGE_NAME" == "Nigate-Lite" ]]; then
    filters+=(--exclude="$prefix/Icons/cyber-eye.svg"
              --exclude="$prefix/Wallpapers/iPhone11 green colour wallpaper.mp4"
              --exclude="$prefix/Wallpapers/iPhone 11 Green.preview.jpg")
  fi
  # swift run 直接读取 BuildConfig；成品只通过图标资源是否存在来控制显示。
  case "$MADE_IN_BADGE" in
    none) ;;
    love-*) filters+=(--include="$prefix/Badges/madewith$MADE_IN_BADGE.svg") ;;
    *) filters+=(--include="$prefix/Badges/madein$MADE_IN_BADGE.svg") ;;
  esac
  if [[ "$SHOW_MY_NAME_BADGE" == true ]]; then
    filters+=(--include="$prefix/Badges/hwuchenglung.svg")
  fi
  if [[ "$SHOW_MIT_LICENSE_BADGE" == true ]]; then
    filters+=(--include="$prefix/Badges/mit-license.svg")
  fi
  filters+=(--exclude="$prefix/Badges/*")
  local directory
  for directory in "$resource_dir"/*/; do
    filters+=(--include="$prefix/$(basename "$directory")/")
  done
  filters+=(--include='/Info.plist' --exclude="$prefix/*")
  rsync -a "${filters[@]}" "$source/" "$target/"

  # ZIPFoundation 静态链接到主程序；随两版成品保留许可证和 SwiftPM 隐私清单。
  cp "$PROJECT_ROOT/.build/checkouts/ZIPFoundation/LICENSE" "$APP/Contents/Resources/ZIPFoundation-LICENSE.txt"
  if [[ -d "$BIN_DIR/ZIPFoundation_ZIPFoundation.bundle" ]]; then
    ditto "$BIN_DIR/ZIPFoundation_ZIPFoundation.bundle" "$APP/Contents/Resources/ZIPFoundation_ZIPFoundation.bundle"
  fi

  local badges="$resources/Badges"
  validate_badge_resource "$badges/madeinchina-1.svg" MadeInBadge "$MADE_IN_BADGE" china-1
  validate_badge_resource "$badges/madeinchina-2.svg" MadeInBadge "$MADE_IN_BADGE" china-2
  validate_badge_resource "$badges/madeintaiwan-1.svg" MadeInBadge "$MADE_IN_BADGE" taiwan-1
  validate_badge_resource "$badges/madeintaiwan-2.svg" MadeInBadge "$MADE_IN_BADGE" taiwan-2
  validate_badge_resource "$badges/madewithlove-1.svg" MadeInBadge "$MADE_IN_BADGE" love-1
  validate_badge_resource "$badges/madewithlove-2.svg" MadeInBadge "$MADE_IN_BADGE" love-2
  validate_badge_resource "$badges/madewithlove-3.svg" MadeInBadge "$MADE_IN_BADGE" love-3
  validate_badge_resource "$badges/hwuchenglung.svg" ShowMyNameBadge "$SHOW_MY_NAME_BADGE" true
  validate_badge_resource "$badges/mit-license.svg" ShowMITLicenseBadge "$SHOW_MIT_LICENSE_BADGE" true

  local help_source="$resource_dir/Help"

  local wallpapers="$resources/Wallpapers"
  if [[ -e "$resources/BuildConfig.plist" || ! -f "$resources/Locales/zh-CN.json" ||
        ! -f "$resources/Flags/earth.svg" || ! -f "$resources/Icons/lite.svg" ||
        ! -f "$resources/Icons/skin.svg" || ! -f "$wallpapers/Anthem of the Heart.jpg" ||
        ! -f "$wallpapers/Anthem of the Heart.preview.jpg" ||
        ! -f "$wallpapers/macos minimal white wallpaper.jpg" || ! -f "$wallpapers/windows11 wallpaper.webp" ]]; then
    echo "Unexpected shared resources in $target" >&2
    exit 1
  fi
  local video="$wallpapers/iPhone11 green colour wallpaper.mp4"
  local poster="$wallpapers/iPhone 11 Green.preview.jpg"
  if [[ "$PACKAGE_NAME" == "Nigate-Lite" ]]; then
    if [[ -e "$resources/Help" || -e "$video" || -e "$poster" || -e "$resources/Icons/cyber-eye.svg" ]]; then
      echo "Unexpected Lite resources in $target" >&2
      exit 1
    fi
    # SwiftPM 资源包也使用蓝青图标，避免从 Bundle.module 取到正式版图标。
    cp "$APP/Contents/Resources/AppIcon-Lite.icns" "$resources/AppIcons/AppIcon.icns"
  elif [[ ! -f "$resources/Icons/cyber-eye.svg" || ! -f "$video" || ! -f "$poster" ]]; then
    echo "Missing Full resources in $target" >&2
    exit 1
  else
    local guide_args=("$help_source" "$resources/Help" "$CYBERPUNK_2027_MODE")
    if [[ "$CYBERPUNK_2027_MODE" == download ]]; then
      guide_args+=("$STAGING_ROOT" "$CYBERPUNK_2027_VERSION")
    fi
    swift "$MACOS_ROOT/Scripts/package-guide.swift" "${guide_args[@]}"
  fi

  # 资源变化后不能沿用 SwiftPM 的原签名。
  if [[ -f "$target/Contents/Info.plist" ]]; then
    codesign "${SIGNING_ARGS[@]}" "$target"
    codesign --verify --strict "$target"
  fi
}

# 两版复用同一次 SwiftPM 和 Xcode 构建，各自组装、签名和公证。
build_app() (
  local PACKAGE_NAME="$1"
  local DIST_DIR="$PROJECT_ROOT/dist"
  local STAGING_ROOT
  # 避免 Finder 在图标及 Info.plist 尚未就绪时缓存半成品。
  mkdir -p "$DIST_DIR"
  STAGING_ROOT="$(mktemp -d "$DIST_DIR/.app-staging.XXXXXX")"
  trap 'rm -rf "$STAGING_ROOT"' EXIT
  APP="$STAGING_ROOT/$PACKAGE_NAME.app"
  APP_PLIST="$APP/Contents/Info.plist"
  mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/bin"
  printf 'APPL????' > "$APP/Contents/PkgInfo"

  cp "$APP_BINARY" "$APP/Contents/MacOS/Nigate"
  chmod +x "$APP/Contents/MacOS/Nigate"
  /usr/bin/install -m 755 "$MACOS_ROOT/Scripts/nigate.sh" "$APP/Contents/Resources/bin/nigate"
  cp "$MACOS_ROOT/Info.plist" "$APP_PLIST"
  # build_app 在子 shell 内运行，all 构建中 Lite 也不能沿用完整版模式。
  if [[ "$PACKAGE_NAME" == Nigate-Lite ]]; then CYBERPUNK_2027_MODE=disabled; fi
  plutil -insert Cyberpunk2027Mode -string "$CYBERPUNK_2027_MODE" "$APP_PLIST"
  validate_plist_value "$APP_PLIST" Cyberpunk2027Mode "$CYBERPUNK_2027_MODE"
  plutil -insert HighlightNigateTextOnUpdate -bool "$HIGHLIGHT_NIGATE_TEXT_ON_UPDATE" "$APP_PLIST"
  validate_plist_value "$APP_PLIST" HighlightNigateTextOnUpdate "$HIGHLIGHT_NIGATE_TEXT_ON_UPDATE"
  plutil -insert UpdateMode -string "$UPDATE_MODE" "$APP_PLIST"
  validate_plist_value "$APP_PLIST" UpdateMode "$UPDATE_MODE"
  if [[ -n "$UPDATE_PUBLIC_KEY" ]]; then
    plutil -insert UpdatePublicKey -string "$UPDATE_PUBLIC_KEY" "$APP_PLIST"
    validate_plist_value "$APP_PLIST" UpdatePublicKey "$UPDATE_PUBLIC_KEY"
  fi
  # macOS 从主应用包读取权限说明，而不是 SwiftPM 的 Nigate_Nigate.bundle。
  cp -R "$MACOS_ROOT/Resources/"*.lproj "$APP/Contents/Resources/"
  plutil -lint "$APP/Contents/Resources/"*.lproj/InfoPlist.strings
  local icon_dir="$MACOS_ROOT/Sources/Nigate/Resources/AppIcons"
  local SOURCE_ICON="$icon_dir/AppIcon.icns"
  cp "$icon_dir/AppIcon-white.icns" "$APP/Contents/Resources/AppIcon-white.icns"
  if [[ "$PACKAGE_NAME" == "Nigate-Lite" ]]; then
    local LITE_ICONSET="$STAGING_ROOT/AppIcon-Lite.iconset"
    swift "$MACOS_ROOT/Scripts/generate-lite-icon.swift" "$SOURCE_ICON" "$LITE_ICONSET"
    iconutil -c icns -o "$APP/Contents/Resources/AppIcon-Lite.icns" "$LITE_ICONSET"
    plutil -replace CFBundleName -string "Nigate Lite" "$APP_PLIST"
    plutil -insert CFBundleDisplayName -string "Nigate Lite" "$APP_PLIST"
    plutil -replace CFBundleIconFile -string AppIcon-Lite "$APP_PLIST"
    validate_plist_value "$APP_PLIST" "CFBundleIconFile" "AppIcon-Lite"
  else
    plutil -insert AllowHelpTextSelection -bool "$ALLOW_HELP_TEXT_SELECTION" "$APP_PLIST"
    validate_plist_value "$APP_PLIST" AllowHelpTextSelection "$ALLOW_HELP_TEXT_SELECTION"
    cp "$SOURCE_ICON" "$APP/Contents/Resources/AppIcon.icns"
  fi
  copy_resources

  # 只读取本次暂存区的 ZIP。源码没有特别篇时仍保留 download，不把旧包信息写入应用。
  local pack_name="Nigate-Cyberpunk2027-$CYBERPUNK_2027_VERSION.zip"
  local pack_zip="$STAGING_ROOT/$pack_name"
  if [[ "$CYBERPUNK_2027_MODE" == download && -f "$pack_zip" ]]; then
    local pack_size
    pack_size="$(stat -f '%z' "$pack_zip")"
    plutil -insert Cyberpunk2027Version -string "$CYBERPUNK_2027_VERSION" "$APP_PLIST"
    plutil -insert Cyberpunk2027Size -integer "$pack_size" "$APP_PLIST"
    validate_plist_value "$APP_PLIST" Cyberpunk2027Version "$CYBERPUNK_2027_VERSION"
    validate_plist_value "$APP_PLIST" Cyberpunk2027Size "$pack_size"
    if [[ -n "$UPDATE_PUBLIC_KEY" ]]; then
      swift "$MACOS_ROOT/Scripts/sign-update.swift" sign "$pack_zip" "$UPDATE_PUBLIC_KEY"
    else
      mv "$pack_zip.hashes.json" "$APP/Contents/Resources/Cyberpunk2027Hashes.json"
    fi
  fi

  # macOS 会列出包内的文件系统扩展，即使它没有可用的模块授权。
  EXTENSION="$APP/Contents/Extensions/NigateFSKitExtension.appex"
  if [[ "$USE_RESTRICTED_ENTITLEMENTS" == "1" ]]; then
    mkdir -p "$APP/Contents/Extensions"
    ditto "$EXTENSION_PRODUCT" "$EXTENSION"
    EXTENSION_PLIST="$EXTENSION/Contents/Info.plist"
    validate_macho_executable "$EXTENSION/Contents/MacOS/NigateFSKitExtension"
    plutil -lint "$EXTENSION_PLIST"
    validate_plist_value "$EXTENSION_PLIST" "CFBundlePackageType" "XPC!"
    validate_plist_value "$EXTENSION_PLIST" "CFBundleExecutable" "NigateFSKitExtension"
    validate_plist_value "$EXTENSION_PLIST" "LSMinimumSystemVersion" "15.4"
    validate_plist_value "$EXTENSION_PLIST" \
      "EXAppExtensionAttributes.EXExtensionPointIdentifier" "com.apple.fskit.fsmodule"
    validate_plist_value "$EXTENSION_PLIST" \
      "EXAppExtensionAttributes.FSSupportsBlockResources" "true"
    validate_plist_value "$EXTENSION_PLIST" "CFBundleShortVersionString" "$MARKETING_VERSION"
    validate_plist_value "$EXTENSION_PLIST" "CFBundleVersion" "$CURRENT_PROJECT_VERSION"
  else
    plutil -insert NigateFSKitExcluded -bool true "$APP_PLIST"
  fi

  validate_macho_executable "$APP/Contents/MacOS/Nigate"
  plutil -lint "$APP_PLIST"
  validate_plist_value "$APP_PLIST" "CFBundlePackageType" "APPL"
  validate_plist_value "$APP_PLIST" "LSMinimumSystemVersion" "14.0"
  validate_plist_value "$APP_PLIST" "CFBundleShortVersionString" "$MARKETING_VERSION"
  validate_plist_value "$APP_PLIST" "CFBundleVersion" "$CURRENT_PROJECT_VERSION"

  if [[ -n "$MOUNT_DRIVER" ]]; then
    local label="io.hoochanlon.github.MountHelper.full"
    if [[ "$PACKAGE_NAME" == "Nigate-Lite" ]]; then label="io.hoochanlon.github.MountHelper.lite"; fi
    local daemon_dir="$APP/Contents/Library/LaunchDaemons"
    local helper="$APP/Contents/MacOS/NigateMountHelper"
    mkdir -p "$daemon_dir"
    /usr/bin/install -m 755 "$BIN_DIR/NigateMountHelper" "$helper"
    /usr/bin/install -m 755 "$MOUNT_DRIVER" "$APP/Contents/MacOS/NigateNTFSDriver"
    validate_macho_executable "$helper"
    validate_macho_executable "$APP/Contents/MacOS/NigateNTFSDriver"
    codesign "${SIGNING_ARGS[@]}" --identifier io.hoochanlon.github.MountHelper "$helper"
    codesign --verify --strict -R="$MOUNT_REQUIREMENT" "$helper"
    plutil -create xml1 "$daemon_dir/$label.plist"
    plutil -insert Label -string "$label" "$daemon_dir/$label.plist"
    plutil -insert BundleProgram -string Contents/MacOS/NigateMountHelper "$daemon_dir/$label.plist"
    plutil -insert MachServices -json "{\"$label\":true}" "$daemon_dir/$label.plist"
    plutil -insert AssociatedBundleIdentifiers -json '["io.hoochanlon.github"]' "$daemon_dir/$label.plist"
    plutil -lint "$daemon_dir/$label.plist"
  fi

  # 正式扩展已由 Xcode 签名；不要用 --deep 重签。通过 mount -F 挂载无需宿主声明 fskit.mount。
  codesign "${SIGNING_ARGS[@]}" "$APP"
  codesign --verify --deep --strict "$APP"
  if [[ -n "$MOUNT_DRIVER" ]]; then
    codesign --verify --strict --all-architectures -R="$MOUNT_REQUIREMENT and identifier \"io.hoochanlon.github\"" "$APP"
    codesign --verify --strict --all-architectures -R="$MOUNT_REQUIREMENT and identifier \"io.hoochanlon.github.NTFSDriver\"" "$APP/Contents/MacOS/NigateNTFSDriver"
  fi
  if codesign -d --entitlements - "$APP" 2>/dev/null | grep -Fq 'com.apple.developer.fskit.mount'; then
    printf '%s\n' '主应用签名不应包含 com.apple.developer.fskit.mount。' >&2
    exit 1
  fi

  if [[ "$USE_RESTRICTED_ENTITLEMENTS" == "1" ]]; then
    codesign --verify --deep --strict "$EXTENSION"
    # --strict 本身也接受 ad-hoc。对宿主和扩展的实际证书另验 Apple 信任链和团队。
    codesign --verify -R="anchor apple generic and certificate leaf[subject.OU] = \"$DEVELOPMENT_TEAM\"" \
      "$EXTENSION" "$APP" || {
        printf '%s\n' 'FSKit 构建要求宿主和扩展均使用指定团队的 Apple 签发证书。' >&2
        exit 1
      }
    # 检查最终包内的签名与嵌入的 profile，而不是源模板。plistlib 按完整键名和布尔类型解析。
    python3 - "$EXTENSION" "$DEVELOPMENT_TEAM" "$FSKIT_PROVISIONING_PROFILE_SPECIFIER" <<'PY'
import datetime
import plistlib
import subprocess
import sys
from pathlib import Path


def require(condition, message):
    if not condition:
        sys.exit("FSKit 签名检查失败：" + message)


def read_plist(command, label):
    try:
        return plistlib.loads(subprocess.check_output(command))
    except (subprocess.CalledProcessError, plistlib.InvalidFileException):
        sys.exit("FSKit 签名检查失败：无法读取" + label)


extension, team, specifier = sys.argv[1:]
contents = Path(extension) / "Contents"
profile_path = contents / "embedded.provisionprofile"
require(profile_path.is_file(), "扩展缺少 embedded.provisionprofile")
profile = read_plist(["security", "cms", "-D", "-i", str(profile_path)], "扩展 profile")
require(specifier in (profile.get("Name"), profile.get("UUID")), "嵌入的 profile 与指定名称或 UUID 不符")
require(team in profile.get("TeamIdentifier", []), "profile 不属于指定团队")
now = datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
require(profile.get("ExpirationDate", datetime.datetime.min) > now, "profile 已过期或缺少有效期")

signed = read_plist(["codesign", "-d", "--entitlements", "-", "--xml", extension], "扩展签名 entitlements")
allowed = profile.get("Entitlements", {})
module = "com.apple.developer.fskit.fsmodule"
require(allowed.get(module) is True, "profile 未授权 " + module)
require(signed.get(module) is True, "扩展实际签名缺少布尔 true 的 " + module)
require(signed.get("com.apple.security.app-sandbox") is True, "扩展未启用 sandbox")
require(signed.get("com.apple.developer.team-identifier") == team, "扩展签名团队不符")

bundle_id = plistlib.loads((contents / "Info.plist").read_bytes())["CFBundleIdentifier"]
app_id = signed.get("com.apple.application-identifier")
require(app_id == allowed.get("com.apple.application-identifier") and
        any(app_id == prefix + "." + bundle_id for prefix in profile.get("ApplicationIdentifierPrefix", [])),
        "扩展签名、profile 与 Bundle ID 不匹配：" + bundle_id)
PY
  elif [[ -e "$EXTENSION" ]]; then
    printf '%s\n' '默认构建不应包含 Nigate FSKit 扩展。' >&2
    exit 1
  fi

  if [[ "$NOTARIZE" == "1" ]]; then
    if [[ -z "$SIGNING_IDENTITY" || -z "$NOTARY_PROFILE" ]]; then
      printf '%s\n' 'NOTARIZE=1 要求同时设置 DEVELOPER_ID_APPLICATION 和 NOTARY_PROFILE。' >&2
      exit 1
    fi
    ARCHIVE="$PROJECT_ROOT/dist/$PACKAGE_NAME-notarization.zip"
    rm -f "$ARCHIVE"
    ditto -c -k --keepParent "$APP" "$ARCHIVE"
    xcrun notarytool submit "$ARCHIVE" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$APP"
    xcrun stapler validate "$APP"
    codesign --verify --deep --strict --verbose=2 "$APP"
  fi

  # 签名和可选公证均成功后，再替换上一次的产物。不能沿用旧 ZIP 的同名签名。
  if [[ -f "$pack_zip" ]]; then
    rm -f "$DIST_DIR/$pack_name.sig"
    mv -f "$pack_zip" "$DIST_DIR/$pack_name"
    printf 'Built %s\n' "$DIST_DIR/$pack_name"
    if [[ -f "$pack_zip.sig" ]]; then
      mv -f "$pack_zip.sig" "$DIST_DIR/$pack_name.sig"
      printf 'Built %s\n' "$DIST_DIR/$pack_name.sig"
    fi
  fi
  local OUTPUT_APP="$DIST_DIR/$PACKAGE_NAME.app"
  rm -rf "$OUTPUT_APP"
  mv "$APP" "$OUTPUT_APP"
  printf 'Built %s\n' "$OUTPUT_APP"
)

for name in "${PACKAGE_NAMES[@]}"; do
  build_app "$name"
done
