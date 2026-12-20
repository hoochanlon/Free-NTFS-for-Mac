#!/bin/bash
# build.sh 和 package-dmg.sh 共用参数和产物名称：正式版为 Nigate.app，Lite 版为 Nigate-Lite.app。
CONFIGURATION=release
EDITION=full

# 日常打包只需修改 macos/BuildConfig.plist；保留环境变量供单次构建覆盖。
if [[ -z "${INCLUDE_CYBERPUNK_2027+x}" ]]; then
  INCLUDE_CYBERPUNK_2027="$(plutil -extract IncludeCyberpunk2027 raw -expect bool -o - "$MACOS_ROOT/BuildConfig.plist")" || {
    printf '%s\n' '请在 macos/BuildConfig.plist 中将 IncludeCyberpunk2027 设为 <true/> 或 <false/>。' >&2
    exit 2
  }
fi
case "$INCLUDE_CYBERPUNK_2027" in
  true|false) ;;
  *)
    printf '%s\n' 'INCLUDE_CYBERPUNK_2027 只能为 true 或 false。' >&2
    exit 2
    ;;
esac

case $# in
  0)
    ;;
  1)
    case "$1" in
      release|debug) CONFIGURATION="$1" ;;
      full) EDITION=full ;;
      lite) EDITION=lite ;;
      all|both) EDITION=both ;;
      *)
        printf 'Usage: %s [lite|all|full|release|debug] [full|lite|both|all]\n' "$0" >&2
        exit 2
        ;;
    esac
    ;;
  2)
    CONFIGURATION="$1"
    EDITION="$2"
    ;;
  *)
    printf 'Usage: %s [lite|all|full|release|debug] [full|lite|both|all]\n' "$0" >&2
    exit 2
    ;;
esac

if [[ ! "$CONFIGURATION" =~ ^(release|debug)$ || ! "$EDITION" =~ ^(full|lite|both|all)$ ]]; then
  printf 'Usage: %s [lite|all|full|release|debug] [full|lite|both|all]\n' "$0" >&2
  exit 2
fi

case "$EDITION" in
  full) PACKAGE_NAMES=(Nigate) ;;
  lite) PACKAGE_NAMES=(Nigate-Lite) ;;
  both|all) EDITION=both; PACKAGE_NAMES=(Nigate Nigate-Lite) ;;
esac
