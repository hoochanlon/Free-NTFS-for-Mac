#!/usr/bin/env python3
"""本地 Pages 预览：每次请求从当前 README*.md 渲染，不读线上快照。

启动（仓库根目录）：

    ./web/preview.sh

或手动安装依赖后启动：

    python3 -m pip install --user markdown PyYAML
    python3 web/_preview_server.py

浏览器打开：

    http://127.0.0.1:4173/_preview.html      简体中文（默认） README.md
    http://127.0.0.1:4173/README.zh-TW.html  正体中文（台湾）
    http://127.0.0.1:4173/README.en.html     英文
    http://127.0.0.1:4173/README.ja.html     日文

改 Markdown 后页面会自动刷新。停掉：终端 Ctrl+C。
端口被占用时：lsof -nP -iTCP:4173 -sTCP:LISTEN
"""
from __future__ import annotations

import json
import re
from hashlib import sha256
from html import escape
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import markdown
import yaml
from markdown.extensions.toc import slugify_unicode

WEB_DIR = Path(__file__).resolve().parent
ROOT = WEB_DIR.parent
CONFIG = WEB_DIR / "_config.yml"
ASSETS = WEB_DIR / "assets"
CD_ROOT = ASSETS / "CD"
WALLPAPER_ROOT = ASSETS / "wallpapers"
POEM_ROOT = ASSETS / "poems"
AUDIO_EXTENSIONS = {".mp3", ".m4a", ".ogg", ".wav"}
COVER_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
PORT = 4173
I18N = ASSETS / "i18n.json"
LANGUAGES = {values["readme"]: lang for lang, values in json.loads(I18N.read_text(encoding="utf-8")).items()}
I18N_SCRIPT = ASSETS / "js" / "i18n.js"
WALLPAPER_INIT = WEB_DIR / "_includes" / "wallpaper-init.html"
BROWSER_CHECK = WEB_DIR / "_includes" / "browser-check.html"
INSPECTOR_ROOT = ASSETS / "images" / "browser-check"
DOWNLOAD = WEB_DIR / "download.html"
WATCHED = (
    BROWSER_CHECK,
    ASSETS / "css" / "browser-check.css",
    INSPECTOR_ROOT,
    CONFIG,
    I18N,
    I18N_SCRIPT,
    WALLPAPER_INIT,
    DOWNLOAD,
    *(ROOT / source for source in LANGUAGES),
    Path(__file__).resolve(),
    ASSETS / "css" / "github-alerts.css",
    ASSETS / "css" / "theme.css",
    ASSETS / "css" / "visitors.css",
    ASSETS / "js" / "visitors.js",
    ASSETS / "css" / "loader.css",
    ASSETS / "js" / "github-alerts.js",
    ASSETS / "js" / "theme.js",
    ASSETS / "js" / "lazy-loader.js",
    ASSETS / "css" / "poem.css",
    ASSETS / "js" / "poem.js",
)
CD_WATCHED = (
    ASSETS / "vendor" / "aplayer-1.10.1" / "APlayer.min.css",
    ASSETS / "css" / "cd-player.css",
    ASSETS / "vendor" / "aplayer-1.10.1" / "APlayer.min.js",
    ASSETS / "vendor" / "wave-2.0.5" / "wave.min.js",
    ASSETS / "js" / "cd-visualizer.js",
    ASSETS / "js" / "cd-player.js",
    ASSETS / "js" / "download.js",
)

PAGES = {"/": "README.md", "/index.html": "README.md", "/_preview.html": "README.md", "/download.html": "download.html"}
for source in LANGUAGES:
    PAGES[f"/{source}"] = source
    PAGES[f"/{Path(source).with_suffix('.html')}"] = source


def cd_files() -> list[Path]:
    """Return CD files in a stable order; an absent CD directory is valid."""
    if not CD_ROOT.is_dir():
        return []
    return sorted(
        (path for path in CD_ROOT.rglob("*") if path.is_file()),
        key=lambda path: path.relative_to(CD_ROOT).as_posix().casefold(),
    )


def cd_assets(config: dict | None = None) -> list[dict[str, str | None]]:
    """Build player metadata in music_playlist order from _config.yml."""
    if config is None:
        config = site_config()
    playlist = config.get("music_playlist", [])
    if not isinstance(playlist, list):
        return []

    files = cd_files()
    audio_by_path = {
        path.relative_to(CD_ROOT).as_posix(): path
        for path in files
        if path.suffix.casefold() in AUDIO_EXTENSIONS
    }
    tracks = []
    for item in playlist:
        if not isinstance(item, dict) or item.get("enabled", True) is False:
            continue
        relative_path = item.get("path")
        if not isinstance(relative_path, str):
            continue
        audio = audio_by_path.get(relative_path)
        if audio is None:
            continue

        folder = audio.parent
        siblings = [path for path in files if path.parent == folder]
        cover = next(
            (path for path in siblings if path.suffix.casefold() in COVER_EXTENSIONS),
            None,
        )
        stem = audio.stem
        artist, separator, name = stem.partition(" - ")
        if not separator:
            artist, name = "", stem
        lrc_names = (f"{stem}.lrc", f"{name}.lrc", f"{folder.name}.lrc")
        sibling_by_name = {path.name.casefold(): path for path in siblings}
        lrc = next(
            (sibling_by_name.get(candidate.casefold()) for candidate in lrc_names
             if sibling_by_name.get(candidate.casefold())),
            None,
        )
        tracks.append(
            {
                "folder": folder.name,
                "name": name,
                "artist": artist,
                "url": "/" + audio.relative_to(ROOT).as_posix(),
                "lrc": "/" + lrc.relative_to(ROOT).as_posix() if lrc else None,
                "cover": "/" + cover.relative_to(ROOT).as_posix() if cover else None,
            }
        )
    return tracks


def site_config() -> dict:
    return yaml.safe_load(CONFIG.read_text(encoding="utf-8")) or {}


def inspector_files() -> list[Path]:
    return sorted(
        path for path in INSPECTOR_ROOT.glob("*")
        if path.is_file() and not path.name.startswith((".", "_", "#"))
    )


def inspector_image(config: dict) -> str:
    available = {path.name for path in inspector_files()}
    requested = str(config.get("browser_check_image") or "auto").strip()
    if requested != "auto" and requested in available:
        return requested
    return next((name for name in ("inspector.webp", "inspector.gif") if name in available), "inspector.svg")


def watched_paths(music: bool) -> tuple[Path, ...]:
    paths = (
        *WATCHED, *inspector_files(), POEM_ROOT, *poem_files(), *POEM_ROOT.glob("*/*.txt"),
        WALLPAPER_ROOT, *wallpaper_files(),
    )
    if not music:
        return paths
    return (*paths, *CD_WATCHED, CD_ROOT, *cd_files())


def poem_files() -> list[Path]:
    return sorted(path for path in POEM_ROOT.glob("*.txt") if path.is_file() and not path.name.startswith("."))


def wallpaper_files() -> list[Path]:
    return sorted(path for path in WALLPAPER_ROOT.glob("*") if path.is_file() and not path.name.startswith("."))


LINK_REWRITES = [
    ('href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html', 'href="/download.html'),
]
LANGUAGE_LINKS = []
for source, lang in LANGUAGES.items():
    target = "/" if source == "README.md" else f"/{Path(source).with_suffix('.html')}"
    LANGUAGE_LINKS.append(f'<link rel="alternate" hreflang="{lang}" href="{target}">')
    for quote in ('"', "'"):
        LINK_REWRITES.append((f"href={quote}{source}{quote}", f'href="{target}"'))

FENCE_RE = re.compile(r"^\s*(```|~~~)")
ALERT_RE = re.compile(r"^>\s*\[!\w+\]")
LIST_RE = re.compile(r"^((?:> ?)*)([ \t]*)([*+-]|\d+\.)([ \t].*)$")
PRE_RE = re.compile(r"<pre>.*?</pre>", re.S)

POEM_HEAD = """<link rel="stylesheet" href="/web/assets/css/poem.css?__QS__">
    <script src="/web/assets/js/poem.js?__QS__" defer data-poems="__POEMS__"></script>"""

CD_HEAD = """<script>
      window.NIGATE_CD_ASSETS = __CD_ASSETS__;
    </script>
    <link rel="stylesheet" href="/web/assets/vendor/aplayer-1.10.1/APlayer.min.css?__QS__">
    <link rel="stylesheet" href="/web/assets/css/cd-player.css?__QS__">
    <script src="/web/assets/vendor/aplayer-1.10.1/APlayer.min.js?__QS__" defer></script>
    <script src="/web/assets/vendor/wave-2.0.5/wave.min.js?__QS__" defer></script>
    <script src="/web/assets/js/cd-visualizer.js?__QS__" defer></script>
    <script src="/web/assets/js/cd-player.js?__QS__" defer></script>"""

TEMPLATE = """<!DOCTYPE html>
<html lang="__LANG__" data-tooltips="__TOOLTIPS__">
  <head>
    <meta charset="UTF-8">
    <meta http-equiv="Cache-Control" content="no-store, no-cache, must-revalidate">
    <meta http-equiv="Pragma" content="no-cache">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Nigate(Free-NTFS-for-Mac)</title>
    __LANGUAGE_LINKS__
    <script>__I18N_SCRIPT__</script>
    {% include wallpaper-init.html %}
    <link rel="icon" type="image/svg+xml" sizes="any" href="/web/assets/images/icons/favicon.svg">
    <script>
      (function () {
        try {
          var saved = localStorage.getItem('nigate-theme');
          var dark = saved ? saved === 'dark' : window.matchMedia('(prefers-color-scheme: dark)').matches;
          document.documentElement.setAttribute('data-theme', dark ? 'dark' : 'light');
        } catch (e) {}
      })();
    </script>
    <link rel="stylesheet" href="https://hoochanlon.github.io/Free-NTFS-for-Mac/assets/css/style.css">
    <link rel="stylesheet" href="/web/assets/css/github-alerts.css?__QS__">
    <link rel="stylesheet" href="/web/assets/css/theme.css?__QS__">
    <link rel="stylesheet" href="/web/assets/css/visitors.css?__QS__">
    <script src="/web/assets/js/visitors.js?__QS__" defer></script>
    __LAZY_HEAD__
    <script src="/web/assets/js/github-alerts.js?__QS__" defer></script>
    <script src="/web/assets/js/theme.js?__QS__" defer></script>
    __POEM_HEAD__
    __CD_HEAD__
  </head>
  <body>
    __BROWSER_CHECK__
    <div id="nigate-home" class="container-lg px-3 my-5 markdown-body main-content">
      __CONTENT__
      <div class="footer border-top border-gray-light mt-5 pt-3 text-right text-gray">
        Local preview of <code>__SOURCE__</code>. Auto-reloads when Markdown changes.
      </div>
    </div>
    <main id="poems" class="container-lg px-3 my-5 markdown-body" aria-labelledby="poems-heading" hidden></main>
    <script src="https://cdnjs.cloudflare.com/ajax/libs/anchor-js/4.1.0/anchor.min.js" crossorigin="anonymous"></script>
    <script>anchors.add();</script>
    <script>
      (function () {
        var stamp = "__STAMP__";
        function check() {
          fetch("/_preview_stamp", { cache: "no-store" })
            .then(function (r) { return r.text(); })
            .then(function (next) { if (next && next !== stamp) location.reload(); })
            .catch(function () {});
        }
        setInterval(check, 800);
        window.addEventListener("pageshow", check);
      })();
    </script>
  </body>
</html>
"""


def source_stamp(music: bool) -> str:
    parts = []
    for path in watched_paths(music):
        try:
            parts.append(f"{path.relative_to(ROOT)}:{path.stat().st_mtime_ns}")
        except OSError:
            parts.append(f"{path.relative_to(ROOT)}:missing")
    # Keep filenames (including quotes and URL delimiters in poem titles) out of scripts and query strings.
    return sha256("|".join(parts).encode("utf-8")).hexdigest()


def expand_gfm_lists(text: str) -> str:
    """GitHub/kramdown 用 2 空格嵌套；python-markdown 要 4 空格。"""
    in_fence = False
    out: list[str] = []
    for line in text.splitlines():
        if FENCE_RE.match(line):
            in_fence = not in_fence
            out.append(line)
            continue
        if in_fence:
            out.append(line)
            continue
        found = LIST_RE.match(line)
        if found:
            quote, indent, marker, rest = found.groups()
            spaces = len(indent.replace("\t", "    "))
            level = (spaces + 1) // 2
            line = f"{quote}{'    ' * level}{marker}{rest}"
        out.append(line)
    return "\n".join(out) + ("\n" if text.endswith("\n") else "")


def isolate_alerts(text: str) -> str:
    """相邻 callout 会被 python-markdown 合成一块引用；插入注释切断。"""
    return re.sub(r"\n{2,}(>\s*\[!\w+\])", r"\n\n<!-- -->\n\n\1", text)


def preprocess_alerts(text: str) -> str:
    """python-markdown 需要空的 > 行，才能把 callout 标题和列表拆开。"""
    lines = text.splitlines()
    out: list[str] = []
    in_alert = False
    for line in lines:
        if ALERT_RE.match(line):
            in_alert = True
            out.append(line)
            continue
        if in_alert:
            if not line.startswith(">"):
                in_alert = False
                out.append(line)
                continue
            body = line[1:].lstrip()
            is_list = body.startswith(("* ", "- ", "+ ")) or re.match(r"\d+\.\s", body)
            prev = out[-1] if out else ""
            prev_list = bool(re.match(r"^>\s*([*+-]|\d+\.)\s", prev))
            if is_list and prev not in {">", "> "} and not prev_list:
                out.append(">")
            out.append(line)
            continue
        out.append(line)
    return "\n".join(out) + ("\n" if text.endswith("\n") else "")


def wrap_fences(html: str) -> str:
    def repl(match: re.Match[str]) -> str:
        block = match.group(0)
        found = re.search(r'class="language-([^"]+)"', block)
        lang = found.group(1) if found else "text"
        return (
            f'<div class="language-{lang} highlighter-rouge">'
            f'<div class="highlight">{block}</div></div>'
        )

    return PRE_RE.sub(repl, html)


def apply_wallpaper_config(template: str, config: dict) -> str:
    template = template.replace("{% include wallpaper-init.html %}", WALLPAPER_INIT.read_text(encoding="utf-8"))
    for key in ("wallpapers", "wallpaper_start"):
        value = json.dumps(config.get(key), ensure_ascii=False)
        template = template.replace("{{ site." + key + " | jsonify | escape }}", escape(value))
    return template


def render(source: str) -> bytes:
    raw = (DOWNLOAD if source == "download.html" else ROOT / source).read_text(encoding="utf-8")
    config = site_config()
    if source == "download.html":
        html = re.sub(r"\A---\n.*?\n---\n", "", raw, count=1, flags=re.S)
        return apply_wallpaper_config(html, config).encode("utf-8")
    lazy_loading = config.get("lazy_loading_enabled") is not False
    liquid_loading_value = "lazy" if lazy_loading else "eager"
    raw = raw.replace(
        '{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}',
        liquid_loading_value,
    )
    text = preprocess_alerts(expand_gfm_lists(isolate_alerts(raw)))
    html = markdown.markdown(
        text,
        extensions=["extra", "sane_lists", "toc"],
        extension_configs={"toc": {"permalink": False, "slugify": slugify_unicode}},
    )
    html = wrap_fences(html)
    for old, new in LINK_REWRITES:
        html = html.replace(old, new)
    music = config.get("music_enabled") is True
    stamp = source_stamp(music)
    tracks = cd_assets(config) if music else []
    lazy_head = ""
    if lazy_loading:
        lazy_head = (
            '<link rel="stylesheet" href="/web/assets/css/loader.css?'
            + stamp.replace("|", "_")
            + '"><script src="/web/assets/js/lazy-loader.js?'
            + stamp.replace("|", "_")
            + '" defer></script>'
        )
    poems = [path.name for path in poem_files()]
    poem_head = ""
    if poems:
        poem_head = POEM_HEAD.replace("__POEMS__", escape(json.dumps(poems, ensure_ascii=False)))
    cd_head = ""
    if tracks:
        cd_json = json.dumps(tracks, ensure_ascii=False, separators=(",", ":"))
        cd_head = CD_HEAD.replace("__CD_ASSETS__", cd_json.replace("<", "\\u003c"))
    browser_check = ""
    if config.get("browser_check_enabled") is True:
        browser_check = BROWSER_CHECK.read_text(encoding="utf-8").replace(
            "{{ site.browser_check_interval | escape }}", escape(str(config.get("browser_check_interval", "")))
        ).replace(
            "{{ inspector.name | default: 'inspector.svg' | escape }}", escape(inspector_image(config))
        )
    page = (
        apply_wallpaper_config(TEMPLATE, config).replace("__LANG__", LANGUAGES[source])
        .replace("__LANGUAGE_LINKS__", "\n    ".join(LANGUAGE_LINKS))
        .replace("__I18N_SCRIPT__", I18N_SCRIPT.read_text(encoding="utf-8"))
        .replace("__TOOLTIPS__", "false" if config.get("tooltips_enabled") is False else "true")
        .replace("__BROWSER_CHECK__", browser_check)
        .replace("__LAZY_HEAD__", lazy_head)
        .replace("__POEM_HEAD__", poem_head)
        .replace("__CD_HEAD__", cd_head)
        .replace("__CONTENT__", html)
        .replace("__SOURCE__", source)
        .replace("__STAMP__", stamp)
        .replace("__QS__", stamp.replace("|", "_"))
    )
    return page.encode("utf-8")


def send_bytes(handler: SimpleHTTPRequestHandler, body: bytes, content_type: str) -> None:
    handler.send_response(200)
    handler.send_header("Content-Type", content_type)
    handler.send_header("Cache-Control", "no-store, no-cache, must-revalidate, max-age=0")
    handler.send_header("Pragma", "no-cache")
    handler.send_header("Expires", "0")
    handler.send_header("Content-Length", str(len(body)))
    handler.end_headers()


class Handler(SimpleHTTPRequestHandler):
    audio_types = {".mp3": "audio/mpeg", ".m4a": "audio/mp4"}
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map, **audio_types}

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def log_message(self, fmt: str, *args) -> None:
        print(fmt % args, flush=True)

    def _dynamic(self):
        path = self.path.split("?", 1)[0]
        if path == "/_preview_stamp":
            body = source_stamp(site_config().get("music_enabled") is True).encode("utf-8")
            send_bytes(self, body, "text/plain; charset=utf-8")
            return body
        source = PAGES.get(path)
        if source is None:
            return None
        body = render(source)
        send_bytes(self, body, "text/html; charset=utf-8")
        return body

    def do_HEAD(self):
        if self._dynamic() is None:
            return super().do_HEAD()

    def _audio_range(self) -> bool:
        # SimpleHTTPRequestHandler ignores Range, which prevents audio seeking.
        request = re.fullmatch(r"bytes=(\d{0,18})-(\d{0,18})", self.headers.get("Range", ""))
        if not request or not any(request.groups()):
            return False
        path = Path(self.translate_path(self.path)).resolve()
        audio_type = self.audio_types.get(path.suffix.lower())
        if not audio_type or not path.is_relative_to(CD_ROOT) or not path.is_file():
            return False
        size = path.stat().st_size
        first, last = request.groups()
        start = int(first) if first else max(0, size - int(last))
        end = min(size - 1, int(last)) if first and last else size - 1
        if start > end:
            self.send_response(416)
            self.send_header("Content-Range", f"bytes */{size}")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return True
        length = end - start + 1
        self.send_response(206)
        self.send_header("Content-Type", audio_type)
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
        self.send_header("Content-Length", str(length))
        self.end_headers()
        with path.open("rb") as audio:
            audio.seek(start)
            self.wfile.write(audio.read(length))
        return True

    def do_GET(self):
        if self._audio_range():
            return
        body = self._dynamic()
        if body is None:
            return super().do_GET()
        self.wfile.write(body)

    def end_headers(self):
        path = self.path.split("?", 1)[0]
        if path not in PAGES and path != "/_preview_stamp":
            self.send_header("Cache-Control", "no-store, no-cache, must-revalidate, max-age=0")
        super().end_headers()


if __name__ == "__main__":
    server = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    print(f"preview http://127.0.0.1:{PORT}/_preview.html", flush=True)
    server.serve_forever()
