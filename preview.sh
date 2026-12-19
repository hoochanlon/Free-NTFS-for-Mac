#!/bin/sh
set -eu

CDPATH= cd "$(dirname "$0")"
venv=.cache/preview-venv
python="$venv/bin/python"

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

if curl -fsS --max-time 1 http://127.0.0.1:4173/_preview.html >/dev/null 2>&1; then
    echo '本地预览服务已在运行：http://127.0.0.1:4173/_preview.html'
    exit 0
fi

exec "$python" _preview_server.py
