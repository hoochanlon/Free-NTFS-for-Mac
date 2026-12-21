#!/bin/sh
# 更新应用素材后运行 sh _sync_web_assets.sh，将网站副本一并提交给 GitHub Pages。
# 只同步 README 和下载页使用的共用素材。
set -eu
CDPATH= cd "$(dirname "$0")"
source_dir=macos/Sources/Nigate/Resources
web_dir=assets/images

case "${1:-}" in
    '') check=false ;;
    --check) check=true ;;
    *) echo "用法：sh $0 [--check]" >&2; exit 2 ;;
esac

sync_asset() {
    src="$source_dir/$1"
    dest="$web_dir/$2/${1##*/}"
    if [ ! -f "$src" ]; then
        echo "找不到应用素材：$src" >&2
        exit 1
    fi
    if cmp -s "$src" "$dest"; then return; fi
    if [ "$check" = true ]; then
        echo "网站素材未同步：$dest，请运行 sh _sync_web_assets.sh" >&2
        exit 1
    fi
    mkdir -p "$web_dir/$2"
    cp "$src" "$dest"
}

sync_asset AppIcons/nigate.svg icons
for flag in cn tw us jp; do
    sync_asset "Flags/$flag.svg" flags
done
sync_asset Support/telegram.png support
sync_asset 'Support/Sponsor Code.png' support
sync_asset Badges/hwuchenglung.svg badges
sync_asset Badges/madeintaiwan-2.svg badges
