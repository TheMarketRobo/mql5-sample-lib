#!/usr/bin/env python3
"""skipped-by-name.py — gitleaks over the files that it skips for their names (hub #602).

gitleaks goes by the name: it never opens a .png, an .svg or a lock file. So a key in a text file called a.png
passed every secret scan. This asks gitleaks itself which names it skips (a planted key under each name: where
it finds none, it did not open the file) and scans those files under a neutral name, with the repository's own
.gitleaks.toml. Of a picture, or any other binary file, it scans the text: its notes, and what stands behind it.

  --tree            what git would commit from this working tree (scripts/secret-scan.sh)
  --staged          what the next commit records (the commit hook)
  --change COMMIT   what HEAD adds to COMMIT or alters in it (hub's CI, whose checkout has no pictures);
                    what this clone lacks is fetched, with GH_TOKEN when it is set
  --root DIR        the repository (default: the one this runs in)

Needs git and gitleaks. Exit: 0 clean · 1 a finding, its value redacted · 2 it could not look.
"""
import argparse
import functools
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
from collections.abc import Callable
from typing import Any

DASHES, KIND = '-' * 5, 'RSA PRIVATE KEY'  # in parts: some hooks refuse a file for these words alone
PLANTED = f'{DASHES}BEGIN {KIND}{DASHES}\n{"Q2FuYXJ5" * 8}\n{DASHES}END {KIND}{DASHES}\n'
OPENED = 'is-opened.txt'
Files = dict[str, Callable[[], bytes]]  # each file's name, and how to read it


class CannotLookError(Exception):
    """Something could not be read or run. Never reported as a pass."""


def text_of(body: bytes) -> bytes:
    """What there is to scan in a file. The other bytes of a binary one only look like keys."""
    if body[:2] in (b'\xff\xfe', b'\xfe\xff'):  # UTF-16, which no rule matches
        return body.decode('utf-16', 'replace').encode()
    return b'\n'.join(re.findall(rb'[\t\n\r -~]{20,}', body)) if b'\0' in body else body


def gitleaks(folder: pathlib.Path, config: pathlib.Path, work: pathlib.Path) -> list[dict[str, Any]]:
    """The findings in a folder, as gitleaks reports them."""
    report = work / 'report.json'
    done = subprocess.run(['gitleaks', 'dir', '.', '--config', str(config), '--ignore-gitleaks-allow', '--gitleaks-ignore-path', str(work),
                           '--redact', '--no-banner', '--no-color', '--log-level', 'warn', '--exit-code', '3',
                           '--report-format', 'json', '--report-path', str(report)],
                          cwd=folder, stdin=subprocess.DEVNULL, capture_output=True, text=True)
    if done.returncode not in (0, 3):
        raise CannotLookError(f'gitleaks exited {done.returncode}: {done.stderr.strip()[-300:]}')
    rows: list[dict[str, Any]] = json.loads(report.read_text(encoding='utf-8'))
    return rows


def skipped(names: list[str], work: pathlib.Path) -> list[str]:
    """The names that gitleaks never opens: a key is planted under each, and it says where it found one."""
    planted, config = work / 'planted', work / 'default.toml'
    config.write_text('[extend]\nuseDefault = true\n', encoding='utf-8')
    for folder in {os.path.dirname(name) for name in names} | {''}:
        os.makedirs(planted / folder, exist_ok=True)
    for name in [OPENED, *names]:
        (planted / name).write_text(PLANTED, encoding='utf-8')
    opened = {os.path.normpath(row['File']) for row in gitleaks(planted, config, work)}
    if OPENED not in opened:
        raise CannotLookError('gitleaks did not find the planted key under an ordinary name')
    return [name for name in names if os.path.normpath(name) not in opened]


class Repository:
    def __init__(self, root: str) -> None:
        self.root = root
        self.env = os.environ | {'GIT_TERMINAL_PROMPT': '0'}

    def git(self, *args: str) -> bytes:
        done = subprocess.run(['git', '-C', self.root, *args], stdin=subprocess.DEVNULL, capture_output=True, env=self.env)
        if done.returncode:
            raise CannotLookError(f'git {args[0]} failed: {done.stderr.decode(errors="replace").strip()[-300:]}')
        out: bytes = done.stdout
        return out

    def tree(self) -> Files:
        """Every file that git would commit from the working tree."""
        names = {os.fsdecode(n) for n in self.git('ls-files', '-z', '--cached', '--others', '--exclude-standard').split(b'\0') if n}
        here = {n: pathlib.Path(self.root, n) for n in names}
        return {n: p.read_bytes for n, p in here.items() if p.is_file() and not p.is_symlink()}

    def changed(self, *between: str) -> Files:
        """Every file that `git diff <between>` adds or alters."""
        rows = self.git('diff', '--raw', '-z', '--no-abbrev', '--no-renames', '--diff-filter=d', *between).split(b'\0')
        files: Files = {}
        # An empty row ends the list. No `strict`: Python 3.9, which macOS brings, does not know it.
        for meta, name in zip(rows[::2], rows[1::2]):  # noqa: B905
            _, kind, _, blob, _ = meta.decode().split()
            if kind.startswith('100'):  # a file: no symlink, no submodule
                files[os.fsdecode(name)] = functools.partial(self.git, 'cat-file', 'blob', blob)
        return files

    def bring(self, commit: str) -> None:
        """Fetch the commit when this clone does not hold it; a CI job's clone holds one commit, and no credential."""
        if os.environ.get('GH_TOKEN'):
            self.env |= {'GIT_CONFIG_COUNT': '1', 'GIT_CONFIG_VALUE_0': 'https://github.com/',
                         'GIT_CONFIG_KEY_0': f'url.https://x-access-token:{os.environ["GH_TOKEN"]}@github.com/.insteadOf'}
        if not self.git('rev-parse', '--is-shallow-repository').startswith(b'true'):
            self.git('rev-parse', '--verify', '--quiet', commit + '^{commit}')
            return
        self.git('fetch', '--quiet', '--no-tags', '--depth=1', '--filter=blob:none', 'origin', commit)

    def bring_files(self, commit: str, names: list[str]) -> None:
        """Their content in one fetch: this kind of diff reads it, and git asks for all that is missing at once."""
        if names:
            self.git('--literal-pathspecs', 'diff', '--numstat', '--no-renames', commit, 'HEAD', '--', *names)


def main() -> int:
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument('--root')
    mode = ask.add_mutually_exclusive_group(required=True)
    mode.add_argument('--tree', action='store_true')
    mode.add_argument('--staged', action='store_true')
    mode.add_argument('--change', metavar='COMMIT')
    args = ask.parse_args()
    root = args.root or Repository('.').git('rev-parse', '--show-toplevel').decode().strip()
    repository = Repository(root)
    if args.change:
        repository.bring(args.change)
    files = repository.tree() if args.tree else repository.changed(*([args.change, 'HEAD'] if args.change else ['--cached']))
    with tempfile.TemporaryDirectory(prefix='skipped-by-name.') as folder:
        work = pathlib.Path(folder)
        neutral = work / 'neutral'
        neutral.mkdir()
        never = skipped(sorted(files), work) if files else []
        if args.change:
            repository.bring_files(args.change, never)
        # Each begins with the planted key: no file looks like a binary one then, and the key tells that it was opened.
        for number, name in enumerate(never):
            (neutral / f'{number}.txt').write_bytes(PLANTED.encode() + text_of(files[name]()))
        own = pathlib.Path(root, '.gitleaks.toml')
        rows = gitleaks(neutral, own if own.is_file() else work / 'default.toml', work) if never else []
    found, opened = set(), set()  # sets: gitleaks reports a private key twice
    for row in rows:
        name, line = never[int(pathlib.Path(row['File']).stem)], row['StartLine'] - PLANTED.count('\n')
        if line > 0:
            found.add((row['RuleID'], name, line))
        else:
            opened.add(name)
    if len(opened) < len(never):
        raise CannotLookError(f'gitleaks did not open {next(name for name in never if name not in opened)!r} under a neutral name')
    said = f'{len(files)} files, {len(never)} with a name that gitleaks never opens, scanned by content'
    if not found:
        print(f'skipped-by-name: PASS — {said}')
        return 0
    print(f'skipped-by-name: FAIL — {said}: {len(found)} finding(s), values redacted:')
    for rule, name, line in sorted(found):
        print(f'  {rule:24s} {name}:{line}')
    print('A real credential: remove it AND rotate it. Anything else: the narrowest allowlist row in .gitleaks.toml, with its')
    print('reason, and by its text (`regexes`): the file is scanned under a neutral name, so a row by `paths` does not match.')
    return 1


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (CannotLookError, OSError, ValueError) as error:
        print(f'skipped-by-name: ERROR — {error}', file=sys.stderr)
        sys.exit(2)
