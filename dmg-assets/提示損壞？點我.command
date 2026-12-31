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

DISPLAY_NAME="${APP_NAME%.app}"
EXIT_PROMPT="按 Return 鍵結束 / Press Return to exit… "

echo "══════════════════════════════════════════════════════"
echo "  ${DISPLAY_NAME} · macOS 開啟提示 / macOS launch warnings"
echo "══════════════════════════════════════════════════════"
echo ""
echo "macOS 可能會顯示「已損壞」或「無法驗證開發者」。"
echo "macOS may report that the app is damaged or the developer cannot be verified."
echo ""
echo "此指令稿會清除應用程式及其內容的所有延伸屬性，包括隔離標記。"
echo "This script clears all extended attributes from the app and its contents,"
echo "including the quarantine flag."
echo "這不會驗證開發者的身分，也不會修復損壞的檔案。"
echo "This does not verify the developer or repair damaged files."
echo ""

APP_PATH="$(resolve_app || true)"

if [ -z "${APP_PATH:-}" ]; then
  echo "找不到 ${APP_NAME}。 / Could not find ${APP_NAME}."
  echo ""
  echo "請選擇以下任一方式，再按兩下此指令稿："
  echo "Try either option below, then double-click this script again:"
  echo "  1. 將 ${APP_NAME} 拖到「應用程式」資料夾。"
  echo "     Drag ${APP_NAME} to the Applications folder."
  echo "  2. 將此指令稿與 ${APP_NAME} 放在同一個資料夾。"
  echo "     Put this script and ${APP_NAME} in the same folder."
  echo ""
  read -r -p "$EXIT_PROMPT"
  exit 1
fi

echo "目標應用程式 / Target app: ${APP_PATH}"
echo "正在清除延伸屬性… / Clearing extended attributes…"
echo ""

if xattr -cr "$APP_PATH"; then
  echo "已清除延伸屬性。 / Extended attributes cleared."
  echo ""
  read -r -p "現在開啟 ${DISPLAY_NAME}？ / Open ${DISPLAY_NAME} now? [Y/n] " answer
  case "${answer:-Y}" in
    [nN]|[nN][oO])
      ;;
    *)
      open "$APP_PATH" 2>/dev/null || true
      ;;
  esac
else
  echo "未能清除所有延伸屬性。以下是執行失敗的指令："
  echo "Could not clear all extended attributes. The following command failed:"
  echo "  xattr -cr \"${APP_PATH}\""
  echo ""
  read -r -p "$EXIT_PROMPT"
  exit 1
fi

echo ""
read -r -p "$EXIT_PROMPT"
