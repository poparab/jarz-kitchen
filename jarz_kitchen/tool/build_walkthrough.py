#!/usr/bin/env python3
"""Builds the walkthrough page images from the screenshot test and refreshes the captions in index.html.

    flutter test --no-pub --tags screenshots test/screenshots      # writes build/walkthrough/<stem>.png
    python tool/build_walkthrough.py                               # PNG -> JPEG in walkthrough/v5/img + captions in index.html

steps.json (next to index.html) is the ONE place the step captions live: each step is
{file: "<stem>.png", stage, who, title, caption, taps, issues}. This script

  1. checks every step in steps.json has build/walkthrough/<stem>.png (missing ones are listed and the run exits 1),
  2. converts each PNG to JPEG (quality 80, max width 780) as <page>/img/<stem>.jpg and removes img/ files of steps that
     no longer exist,
  3. rewrites `const STEPS = [...]` in index.html from steps.json, plus the image size and the "screens checked" count.

Needs Pillow (pip install pillow). Options: --shots DIR (default build/walkthrough next to this tool folder, for example
the unzipped CI artifact `walkthrough-shots`), --page DIR (default ../../walkthrough/v5 relative to the app folder).
"""
import argparse
import json
import re
import sys
from pathlib import Path

try:
    from PIL import Image
except ImportError:  # pragma: no cover
    sys.exit('Pillow is required: pip install pillow')

APP = Path(__file__).resolve().parent.parent
MAX_WIDTH = 780
QUALITY = 80


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--shots', type=Path, default=APP / 'build' / 'walkthrough')
    ap.add_argument('--page', type=Path, default=(APP / '..' / '..' / 'walkthrough' / 'v5').resolve())
    args = ap.parse_args()

    steps_path = args.page / 'steps.json'
    index_path = args.page / 'index.html'
    img_dir = args.page / 'img'
    steps = json.loads(steps_path.read_text(encoding='utf-8'))
    stems = [Path(s['file']).stem for s in steps]

    missing = [s for s in stems if not (args.shots / f'{s}.png').exists()]
    known = {f'{s}.png' for s in stems}
    extra = sorted(p.name for p in args.shots.glob('*.png') if p.name not in known)
    if missing:
        print(f'MISSING screenshots for {len(missing)} step(s): {", ".join(missing)}')
    if extra:
        print(f'note: {len(extra)} screenshot(s) have no step in steps.json: {", ".join(extra)}')

    img_dir.mkdir(parents=True, exist_ok=True)
    size = None
    done = 0
    for stem in stems:
        src = args.shots / f'{stem}.png'
        if not src.exists():
            continue
        im = Image.open(src).convert('RGB')
        if im.width > MAX_WIDTH:
            im = im.resize((MAX_WIDTH, round(im.height * MAX_WIDTH / im.width)), Image.LANCZOS)
        im.save(img_dir / f'{stem}.jpg', 'JPEG', quality=QUALITY, optimize=True, progressive=True)
        size = size or im.size
        done += 1
    keep = {f'{s}.jpg' for s in stems}
    for old in img_dir.glob('*'):
        if old.is_file() and old.name not in keep:
            old.unlink()
            print(f'removed stale image {old.name}')

    html = index_path.read_text(encoding='utf-8')
    steps_js = json.dumps(steps, ensure_ascii=False)
    html, n = re.subn(r'^const STEPS = .*$', lambda _: 'const STEPS = ' + steps_js + ';', html, count=1, flags=re.M)
    if n != 1:
        print('index.html has no "const STEPS = ..." line to refresh')
        return 2
    if size:
        html = re.sub(r'width="\d+" height="\d+"', f'width="{size[0]}" height="{size[1]}"', html)
    html = re.sub(r'<b>\d+</b>screens', f'<b>{len(steps)}</b>screens', html, count=1)
    index_path.write_text(html, encoding='utf-8')
    print(f'{done} images written to {img_dir}, {len(steps)} captions refreshed in {index_path.name}')
    return 1 if missing else 0


if __name__ == '__main__':
    sys.exit(main())
