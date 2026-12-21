#!/bin/sh
set -eu

CDPATH= cd "$(dirname "$0")"
venv=.cache/preview-venv
python="$venv/bin/python"
url=http://127.0.0.1:4173/_preview.html

case "${1:-start}" in
    start) action=start ;;
    restart|--restart) action=restart ;;
    *) echo "用法：$0 [start|restart]" >&2; exit 2 ;;
esac

# 提醒先更新 README 和 Pages 的共用素材，不在预览时覆盖工作区改动。
if [ -d macos/Sources/Nigate/Resources ]; then
    sh _sync_web_assets.sh --check
fi

if [ ! -x "$python" ]; then
    if ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))' 2>/dev/null; then
        echo '本地网页预览需要 Python 3.9 或更高版本，请安装后重试。' >&2
        exit 1
    fi
    python3 -m venv "$venv"
fi

if ! "$python" -c 'import yaml; from markdown.extensions.toc import slugify_unicode' 2>/dev/null; then
    "$python" -m pip install Markdown PyYAML
fi

if [ "$action" = restart ]; then
    if ! command -v lsof >/dev/null 2>&1; then
        echo '重启需要 lsof。也可以在原终端按 Ctrl+C 后重新运行 ./preview.sh。' >&2
        exit 1
    fi
    pid=$(lsof -nP -t -iTCP@127.0.0.1:4173 -sTCP:LISTEN || true)
    if [ -n "$pid" ]; then
        # 只停止当前项目的预览服务，不能仅凭端口号终止进程。
        case "$pid" in
            *[!0-9]*|0) echo '无法确定唯一的预览进程，取消重启。' >&2; exit 1 ;;
        esac
        cmd=$(ps -ww -p "$pid" -o command= || true)
        case "$cmd" in
            *[Pp]ython*" _preview_server.py"|*[Pp]ython*" $(pwd -P)/_preview_server.py") ;;
            *) echo '4173 端口由其他程序占用，未终止该进程。' >&2; exit 1 ;;
        esac
        if ! lsof -a -p "$pid" -d cwd -t . >/dev/null 2>&1; then
            echo '无法确认预览服务属于当前项目，取消重启。' >&2
            exit 1
        fi
        echo "正在重启本地预览服务（PID ${pid}）…"
        kill -TERM "$pid"
        tries=0
        while kill -0 "$pid" 2>/dev/null; do
            if [ "$tries" -ge 50 ]; then
                echo '等待预览服务退出超时，请在原终端按 Ctrl+C 后重试。' >&2
                exit 1
            fi
            sleep 0.1
            tries=$((tries + 1))
        done
    fi
elif curl -fsS --max-time 1 "$url" >/dev/null 2>&1; then
    echo "本地预览服务已在运行：$url"
    exit 0
fi

exec "$python" _preview_server.py
