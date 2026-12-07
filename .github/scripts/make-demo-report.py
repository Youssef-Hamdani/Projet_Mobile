#!/usr/bin/env python3
"""Build a self-contained HTML report from evidence actually produced by CI."""
import base64
import html
import json
import os
from pathlib import Path

out = Path('demo-report')
out.mkdir(exist_ok=True)
esc = lambda value: html.escape(str(value))
summary = out / 'test-summary.json'
snapshot = out / 'snapshot.json'
images = sorted(Path('screenshots').rglob('*.png')) if Path('screenshots').exists() else []
parts = ['<!doctype html><html lang="en"><meta charset="utf-8"><title>Journal CI demo</title>',
         '<style>body{font:16px system-ui;max-width:960px;margin:2rem auto;padding:0 1rem}img{max-width:100%;max-height:700px}pre{white-space:pre-wrap;overflow-wrap:anywhere;background:#eee;padding:1rem}</style>',
         '<h1>Journal CI demo</h1>',
         f'<p>Run: {esc(os.getenv("GITHUB_RUN_ID", "unknown"))} · Commit: {esc(os.getenv("GITHUB_SHA", "unknown"))} · Test step: {esc(os.getenv("TEST_STEP_OUTCOME") or "unknown")}</p>']
for title, path in [('Test summary', summary), ('Demo snapshot', snapshot)]:
    parts.append(f'<h2>{title}</h2>')
    if path.is_file():
        try:
            content = json.dumps(json.loads(path.read_text(encoding='utf-8')), indent=2, ensure_ascii=False)
        except (ValueError, OSError):
            content = 'Evidence exists but could not be read as JSON.'
        parts.append(f'<pre>{esc(content)}</pre>')
    else:
        parts.append('<p>Evidence was not produced.</p>')
parts.append('<h2>Screenshots</h2>')
if not images:
    parts.append('<p>No screenshots were produced.</p>')
for image in images:
    data = base64.b64encode(image.read_bytes()).decode('ascii')
    parts.append(f'<h3>{esc(image.name)}</h3><img alt="{esc(image.name)}" src="data:image/png;base64,{data}">')
parts.append('</html>')
(out / 'index.html').write_text('\n'.join(parts), encoding='utf-8')
