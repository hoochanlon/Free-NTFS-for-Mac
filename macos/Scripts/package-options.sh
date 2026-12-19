#!/bin/bash
# build.sh 和 package-dmg.sh 共用参数和产物名称，安装后两版仍叫 Nigate.app。
CONFIGURATION=release
EDITION=full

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
