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

read_build_flag IncludeCyberpunk2027 INCLUDE_CYBERPUNK_2027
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
