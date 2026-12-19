#!/bin/bash
# build.sh 和 package-dmg.sh 共用参数和产物名称，安装后两版仍叫 Nigate.app。
CONFIGURATION="${1:-release}"
EDITION="${2:-full}"

if [[ $# -gt 2 || ! "$CONFIGURATION" =~ ^(release|debug)$ || ! "$EDITION" =~ ^(full|lite|both)$ ]]; then
  printf 'Usage: %s [release|debug] [full|lite|both]\n' "$0" >&2
  exit 2
fi

case "$EDITION" in
  full) PACKAGE_NAMES=(Nigate) ;;
  lite) PACKAGE_NAMES=(Nigate-Lite) ;;
  both) PACKAGE_NAMES=(Nigate Nigate-Lite) ;;
esac
