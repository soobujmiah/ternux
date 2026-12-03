#!/usr/bin/env python3
"""Keep both scope inventories aligned with tracked Markdown and Astro routes."""
import re
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
repo = subprocess.run(['git', 'rev-parse', '--show-toplevel'], cwd=root, text=True, capture_output=True)
if repo.returncode or Path(repo.stdout.strip()) != root:
    print('SKIP: documentation inventory needs a Git checkout')
    raise SystemExit(0)
tracked = set(subprocess.check_output(
    ['git', 'ls-files', '*.md', 'src/pages/*.astro', 'src/pages/**/*.astro', 'src/data/navigation.ts'],
    cwd=root, text=True).splitlines())
for file in ('docs/DOCUMENT-SCOPE.md', 'bn/docs/DOCUMENT-SCOPE.md'):
    text = (root / file).read_text()
    listed = set(re.findall(r'^\| `([^`]+)` \| (?:PUBLISHED_SOURCE|HISTORICAL_RELEASE|NEXT_FUTURE|NEXT_ACTIVE|SHARED_REFERENCE|DEPRECATED|REPOSITORY_AUDIT|NEEDS_REVIEW) \|', text, re.M))
    missing = sorted(tracked - listed)
    stale = sorted(listed - tracked)
    assert not missing and not stale, f'{file}: missing={missing}, stale={stale}'
print(f'PASS: both documentation inventories cover {len(tracked)} tracked paths')
