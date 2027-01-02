#!/bin/bash
# build.sh 和 package-dmg.sh 共用参数和产物名称。
case "$#:${1-}" in
  0:)     PACKAGE_NAMES=(Nigate) ;;
  1:lite) PACKAGE_NAMES=(Nigate-Lite) ;;
  1:all)  PACKAGE_NAMES=(Nigate Nigate-Lite) ;;
  *)
    printf 'Usage: %s [lite|all]\n' "$0" >&2
    exit 2
    ;;
esac

# 日常打包只需修改 macos/BuildConfig.plist；保留环境变量供单次构建覆盖。
read_build_flag() {
  local key="$1" variable="$2" value
  if [[ -z "${!variable+x}" ]]; then
    value="$(plutil -extract "$key" raw -expect bool -o - "$MACOS_ROOT/BuildConfig.plist")" || {
      printf '请在 macos/BuildConfig.plist 中将 %s 设为 <true/> 或 <false/>。\n' "$key" >&2
      exit 2
    }
    printf -v "$variable" '%s' "$value"
  fi
  case "${!variable}" in
    true|false) ;;
    *)
      printf '%s 只能为 true 或 false。\n' "$variable" >&2
      exit 2
      ;;
  esac
}

# 单次覆盖优先于配置；同一来源同时提供新旧选项时以新选项为准。
if [[ -z "${CYBERPUNK_2027_MODE+x}" ]]; then
  if [[ -n "${INCLUDE_CYBERPUNK_2027+x}" ]] || {
    ! plutil -type Cyberpunk2027Mode "$MACOS_ROOT/BuildConfig.plist" >/dev/null 2>&1 &&
    plutil -type IncludeCyberpunk2027 "$MACOS_ROOT/BuildConfig.plist" >/dev/null 2>&1
  }; then
    read_build_flag IncludeCyberpunk2027 INCLUDE_CYBERPUNK_2027
    if [[ "$INCLUDE_CYBERPUNK_2027" == true ]]; then
      CYBERPUNK_2027_MODE=bundled
    else
      CYBERPUNK_2027_MODE=disabled
    fi
  elif plutil -type Cyberpunk2027Mode "$MACOS_ROOT/BuildConfig.plist" >/dev/null 2>&1; then
    CYBERPUNK_2027_MODE="$(plutil -extract Cyberpunk2027Mode raw -expect string -o - "$MACOS_ROOT/BuildConfig.plist")" || exit 2
  else
    CYBERPUNK_2027_MODE=download
  fi
fi
case "$CYBERPUNK_2027_MODE" in
  bundled|download|disabled) ;;
  *) printf 'Cyberpunk2027Mode / CYBERPUNK_2027_MODE 只能为 bundled、download 或 disabled。\n' >&2; exit 2 ;;
esac
if [[ "${1-}" == lite ]]; then CYBERPUNK_2027_MODE=disabled; fi

if [[ -z "${CYBERPUNK_2027_VERSION+x}" ]]; then
  if plutil -type Cyberpunk2027Version "$MACOS_ROOT/BuildConfig.plist" >/dev/null 2>&1; then
    CYBERPUNK_2027_VERSION="$(plutil -extract Cyberpunk2027Version raw -expect string -o - "$MACOS_ROOT/BuildConfig.plist")" || exit 2
  else
    # 兼容尚未配置独立版本号的旧版 BuildConfig.plist。
    CYBERPUNK_2027_VERSION=1.0.0
  fi
fi
if [[ ! "$CYBERPUNK_2027_VERSION" =~ ^(0|[1-9][0-9]*)([.](0|[1-9][0-9]*)){2}$ ]]; then
  printf 'Cyberpunk2027Version / CYBERPUNK_2027_VERSION 必须是三段非负整数，不允许前导零（例如 1.0.0）。\n' >&2
  exit 2
fi
# 旧配置缺少此键时保留手册原有的选中行为。
if [[ -z "${ALLOW_HELP_TEXT_SELECTION+x}" ]] && ! plutil -type AllowHelpTextSelection "$MACOS_ROOT/BuildConfig.plist" >/dev/null 2>&1; then
  ALLOW_HELP_TEXT_SELECTION=true
fi
read_build_flag AllowHelpTextSelection ALLOW_HELP_TEXT_SELECTION
read_build_flag HighlightNigateTextOnUpdate HIGHLIGHT_NIGATE_TEXT_ON_UPDATE
read_build_flag ShowMyNameBadge SHOW_MY_NAME_BADGE
read_build_flag ShowMITLicenseBadge SHOW_MIT_LICENSE_BADGE

UPDATE_MODE="$(plutil -extract UpdateMode raw -expect string -o - "$MACOS_ROOT/BuildConfig.plist")" || exit 2
UPDATE_PUBLIC_KEY="$(plutil -extract UpdatePublicKey raw -expect string -o - "$MACOS_ROOT/BuildConfig.plist")" || exit 2
case "$UPDATE_MODE" in
  browser|download) ;;
  *) printf 'UpdateMode 只能为 browser 或 download。\n' >&2; exit 2 ;;
esac
if [[ -n "$UPDATE_PUBLIC_KEY" && ! "$UPDATE_PUBLIC_KEY" =~ ^[A-Za-z0-9+/]{43}=$ ]]; then
  printf 'UpdatePublicKey 应为 Base64 编码的 32 字节 Ed25519 公钥。\n' >&2
  exit 2
fi

# 优先使用新选项，兼容仍用旧布尔开关的构建环境和本地配置。
if [[ -z "${MADE_IN_BADGE+x}" ]]; then
  if [[ -n "${SHOW_MADE_IN_TAIWAN_BADGE+x}" ]] || {
    ! plutil -type MadeInBadge "$MACOS_ROOT/BuildConfig.plist" >/dev/null 2>&1 &&
    plutil -type ShowMadeInTaiwanBadge "$MACOS_ROOT/BuildConfig.plist" >/dev/null 2>&1
  }; then
    read_build_flag ShowMadeInTaiwanBadge SHOW_MADE_IN_TAIWAN_BADGE
    if [[ "$SHOW_MADE_IN_TAIWAN_BADGE" == true ]]; then
      MADE_IN_BADGE=taiwan-1
    else
      MADE_IN_BADGE=none
    fi
  else
    MADE_IN_BADGE="$(plutil -extract MadeInBadge raw -expect string -o - "$MACOS_ROOT/BuildConfig.plist")" || exit 2
  fi
fi
case "$MADE_IN_BADGE" in
  china|taiwan) MADE_IN_BADGE="${MADE_IN_BADGE}-1" ;; # 兼容旧配置
  china-1|china-2|taiwan-1|taiwan-2|love-1|love-2|love-3|none) ;;
  *)
    printf 'MadeInBadge / MADE_IN_BADGE 只能为 china-1、china-2、taiwan-1、taiwan-2、love-1、love-2、love-3 或 none。\n' >&2
    exit 2
    ;;
esac
