"""Rebuild the offline catalog from the same rows and IDs as sprout-fresh."""
import json
from pathlib import Path
from stage_sprout_archive import records

rows = []
for row in records():
    path = row.pop('storage_path')
    row['image_url'] = 'https://ik.imagekit.io/9dzblrwme/recipe_images/' + Path(path).name
    for key in ['image_source', 'course', 'data_source']:
        row.pop(key)
    rows.append(row)
assert len({r['id'] for r in rows}) == len(rows) == 4225
out = Path(__file__).resolve().parents[1] / 'assets' / 'catalog.json'
out.write_text(json.dumps(rows, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
print(len(rows), out.stat().st_size)
