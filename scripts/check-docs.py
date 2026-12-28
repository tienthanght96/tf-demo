#!/usr/bin/env python3
"""Checks that relative links in the Markdown files resolve and that AGENTS.md stays a short map."""
import pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
PAGES = [*ROOT.glob('*.md'), *ROOT.glob('docs/**/*.md')]
LINK = re.compile(r'\]\(([^)\s#]+)')

errors = [f'{p.relative_to(ROOT)}: broken link {to}' for p in PAGES for to in LINK.findall(p.read_text())
          if not to.startswith(('http:', 'https:', 'mailto:')) and not (p.parent / to).exists()]
if len((ROOT / 'AGENTS.md').read_text().splitlines()) > 100:
    errors.append('AGENTS.md is over 100 lines: move detail into docs/')
print('\n'.join(errors) if errors else f'docs: {len(PAGES)} pages, all links resolve')
sys.exit(1 if errors else 0)
