#!/bin/bash
# Nigate - 移除 macOS 隔離屬性（解決「已損壞」或「無法驗證開發者」的問題）
# 按兩下即可執行；可在 DMG 內或安裝至「應用程式」後使用

set -u

APP_NAME="Nigate.app"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

candidates=(
  "/Applications/${APP_NAME}"
  "${SCRIPT_DIR}/${APP_NAME}"
  "${HOME}/Applications/${APP_NAME}"
  "${HOME}/Desktop/${APP_NAME}"
  "${HOME}/Downloads/${APP_NAME}"
)

resolve_app() {
  local path
  for path in "${candidates[@]}"; do
    if [ -d "$path" ]; then
      printf '%s\n' "$path"
      return 0
    fi
  done
  return 1
}

echo "══════════════════════════════════════"
echo "  Nigate · 解除「已損壞」限制"
echo "══════════════════════════════════════"
echo ""
echo "此指令稿會移除應用程式的隔離屬性（quarantine），"
echo "用於處理未簽署的應用程式出現「已損壞」或「無法驗證開發者」的提示。"
echo ""

APP_PATH="$(resolve_app || true)"

if [ -z "${APP_PATH:-}" ]; then
  echo "找不到 ${APP_NAME}。"
  echo ""
  echo "請先選擇下列其中一種方式："
  echo "  1. 將 Nigate.app 拖到「應用程式」後，再執行此指令稿"
  echo "  2. 將此指令稿與 Nigate.app 放在同一個資料夾後，按兩下指令稿即可執行"
  echo ""
  read -r -p "按 Return 鍵結束..."
  exit 1
fi

echo "目標應用程式：${APP_PATH}"
echo "正在移除隔離屬性..."
echo ""

if xattr -cr "$APP_PATH"; then
  echo "處理完成。請重新開啟 Nigate。"
  echo ""
  read -r -p "是否現在開啟 Nigate？[Y/n] " answer
  case "${answer:-Y}" in
    [nN]|[nN][oO])
      ;;
    *)
      open "$APP_PATH" 2>/dev/null || true
      ;;
  esac
else
  echo "處理失敗。請在「終端機」中手動執行："
  echo "  xattr -cr \"${APP_PATH}\""
  echo ""
  read -r -p "按 Return 鍵結束..."
  exit 1
fi

echo ""
read -r -p "按 Return 鍵結束..."
