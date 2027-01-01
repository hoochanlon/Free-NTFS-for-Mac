#!/usr/bin/env python3
# /// script
# dependencies = ["opencc-python-reimplemented"]
# ///
"""使用 OpenCC 批量转换简繁中文。默认预览，确认后加 --apply。

    python3 -m pip install opencc-python-reimplemented
    python3 web/_convert_zh.py                      # 预览专辑、歌词和壁纸转台湾繁体
    python3 web/_convert_zh.py --apply              # 执行，同步更新站点引用
    python3 web/_convert_zh.py --to cn/tw --diff    # 预览转简体，显示文本差异
    python3 web/_convert_zh.py "我的歌词" --rename   # 指定其他文件或目录，连同名称转换

也可用 uv run web/_convert_zh.py 代替 python3 web/_convert_zh.py。仅处理 UTF-8 文本。
简繁转换并不完全可逆，专有名词请先核对；执行前请备份未纳入版本控制的文件。
"""
from __future__ import annotations

import argparse
from contextlib import ExitStack
from difflib import unified_diff
from pathlib import Path
import re
import shutil
from tempfile import NamedTemporaryFile
import unicodedata

ROOT = Path(__file__).resolve().parent
CD = ROOT / 'assets/CD'
WALL = ROOT / 'assets/wallpapers'
TEXT = {'.lrc', '.txt', '.md', '.srt', '.vtt'}
WEB = ('../_config.yml', 'assets/i18n.json', 'assets/js/cd-player.js',
       'assets/css/theme.css', 'download.html')
KANA = re.compile(r'[ぁ-ヿｦ-ﾟ]')


def converter(to):
    try:
        from opencc import OpenCC
    except ImportError:
        raise SystemExit('请先运行：python3 -m pip install opencc-python-reimplemented')
    cc = OpenCC('s2tw' if to == 'tw' else 'tw2s')

    def convert(line):
        # 保留含假名的日文；“歌手 - 日文曲名”仍转换歌手名。
        if KANA.search(line):
            artist, sep, title = line.partition(' - ')
            return convert(artist) + sep + title if sep else line
        value = cc.convert(line)
        if to == 'tw':
            # 词典无法判断的本项目专名。
            value = (value.replace('我愛臺妹', '我愛台妹').replace('張震岳', '張震嶽')
                     .replace('林𬀩哲', '林暐哲').replace('台中火車站', '臺中火車站'))
        return value

    return convert


def walk(path):
    if path.is_symlink():
        return
    if path.is_dir():
        for child in sorted(path.iterdir()):
            if not child.name.startswith('.'):
                yield from walk(child)
    elif not path.is_file():
        raise ValueError(f'找不到普通文件或目录：{path}')
    yield path  # 先子项后父目录，重命名时旧路径仍然有效。


def update_references(text, refs):
    # 仅匹配完整路径、文件名或壁纸 URL，不转换其它语种的界面文案。
    for old, new in refs.items():
        for quote in ('"', "'"):
            text = text.replace(quote + old + quote, quote + new + quote)
            text = text.replace('/wallpapers/' + old + quote, '/wallpapers/' + new + quote)
    return text


def plan(args, convert):
    edits, moves, targets = {}, {}, {}
    paths = args.paths or [CD, WALL]
    for start in paths:
        if start.is_symlink():
            raise ValueError(f'不处理符号链接：{start}')
        for src in walk(start.resolve()):
            media = CD in src.parents or WALL in src.parents
            if (media or args.rename) and src not in (ROOT, CD, WALL):
                dst = src.with_name(convert(src.name))
                if dst != src:
                    key = unicodedata.normalize('NFC', str(dst)).casefold()
                    if dst.exists() or dst.is_symlink() or targets.get(key, src) != src:
                        raise ValueError(f'重名冲突：{src} → {dst}，不会覆盖')
                    moves[src] = dst
                    targets[key] = src
            if src.is_file() and src.suffix.lower() in TEXT:
                old = src.read_bytes().decode('utf-8')
                new = re.sub(r'[^\r\n]+', lambda m: convert(m[0]), old)
                if old != new:
                    edits[src] = (old, new)

    # 目录名变化也会影响其中名称不变的歌曲。只同步实际发生的改名。
    refs = {}
    for base in (CD, WALL):
        if not any(base in src.parents for src in moves):
            continue
        for src in walk(base):
            if src.is_file():
                dst = moves.get(src, src)
                for parent in src.parents:
                    if parent == base:
                        break
                    if parent in moves:
                        dst = moves[parent] / dst.relative_to(parent)
                if src != dst:
                    refs[src.relative_to(base).as_posix()] = dst.relative_to(base).as_posix()
    if refs:
        for name in WEB:
            path = ROOT / name
            if path.is_symlink():
                raise ValueError(f'不处理符号链接：{path}')
            old = path.read_bytes().decode('utf-8')
            new = update_references(old, refs)
            if old != new:
                edits[path] = (old, new)
    return edits, moves


def write(path, text):
    with NamedTemporaryFile(dir=path.parent, delete=False) as out:
        tmp = Path(out.name)
        try:
            out.write(text.encode('utf-8'))
            out.close()
            shutil.copymode(path, tmp)
            tmp.replace(path)
        finally:
            tmp.unlink(missing_ok=True)


def apply(edits, moves):
    with ExitStack() as rollback:
        for path, (old, new) in edits.items():
            write(path, new)
            rollback.callback(write, path, old)
        for src, dst in sorted(moves.items(), key=lambda pair: -len(pair[0].parts)):
            if dst.exists() or dst.is_symlink():
                raise FileExistsError(dst)
            src.rename(dst)
            rollback.callback(dst.rename, src)
        rollback.pop_all()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('paths', nargs='*', type=Path, help='文件或目录（支持 lrc、txt、md、srt、vtt）')
    parser.add_argument('--to', choices=('tw', 'cn'), default='tw', help='tw 台湾繁体（默认），cn 简体')
    parser.add_argument('--rename', action='store_true', help='同时转换自选路径的文件名和目录名（项目音乐和壁纸默认启用）')
    parser.add_argument('--diff', action='store_true', help='显示文本差异')
    parser.add_argument('--apply', action='store_true', help='确认写入，否则只预览')
    args = parser.parse_args()
    try:
        edits, moves = plan(args, converter(args.to))
        for src, dst in moves.items():
            print(f'改名：{src} → {dst.name}')
        for path, (old, new) in edits.items():
            print(f'文本：{path}')
            if args.diff:
                print('\n'.join(unified_diff(old.splitlines(), new.splitlines(), n=1, lineterm='')))
        if args.apply:
            apply(edits, moves)
        print(f'{len(edits)} 个文本文件，{len(moves)} 项改名。',
              '已执行。' if args.apply else '仅预览，未写入。加 --apply 执行。')
    except (OSError, ValueError) as exc:
        parser.exit(1, f'转换中止：{exc}\n')


if __name__ == '__main__':
    main()
