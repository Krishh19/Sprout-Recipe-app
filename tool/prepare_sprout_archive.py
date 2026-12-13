"""Prepare Sprout's cuisines.csv archive locally. No network or Supabase writes.

Python 3.11+ and Pillow 12.2.0 with WebP. Run with --audit for matching only.
Keep the resulting folder together. Upload only paths in recipes.csv.
"""
import argparse
import csv
import hashlib
import io
import json
import os
import sys
import tempfile
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / ".sprout-images" / "packages"))
try:
    from PIL import Image, ImageOps, features
except ImportError:
    sys.exit("Install Pillow with: python -m pip install Pillow==12.2.0")

DEFAULT = Path.home() / "Downloads" / "Compressed" / "archive"
EXTRA = ["source_row", "local_image", "source_sha256", "storage_path",
         "webp_bytes", "webp_sha256", "duplicate_of_row", "review"]


def digest(data):
    return hashlib.sha256(data).hexdigest()


def match(folder):
    with (folder / "cuisines.csv").open(encoding="utf-8-sig", newline="") as src:
        reader = csv.DictReader(src)
        fields = reader.fieldnames or []
        if not {"name", "ingredients", "image_url", "instructions"} <= set(fields):
            raise ValueError("Unexpected CSV columns")
        if set(fields).intersection(EXTRA):
            raise ValueError("Use the original cuisines.csv")
        rows = list(reader)
    images = [p for p in folder.rglob("*") if p.is_file()
              and p.suffix.lower() in (".jpg", ".jpeg")]
    images.sort(key=lambda p: int(p.name.split(".", 1)[0]))
    if not rows or len(images) != len(rows):
        raise ValueError(f"{len(rows)} rows and {len(images)} images. Check the input folder.")
    seen_rows, photos, numbers = {}, {}, set()
    for index, (row, path) in enumerate(zip(rows, images), 1):
        if None in row or None in row.values():
            raise ValueError(f"Malformed CSV record {index}")
        # Numbering has gaps. Require the URL filename to confirm each match.
        number, filename = path.name.split(".", 1)
        expected = unquote(urlsplit(row["image_url"]).path.split("/")[-1])
        if int(number) in numbers or expected.casefold() != filename.casefold():
            raise ValueError(f"Image mismatch at record {index}: {expected} vs {path.name}")
        numbers.add(int(number))
        key = tuple(row.values())
        duplicate = seen_rows.get(key, "")
        seen_rows.setdefault(key, index)
        flags = ["missing_" + f for f in ("name", "ingredients", "instructions",
                 "diet", "course", "cuisine", "prep_time") if not row.get(f, "").strip()]
        if duplicate:
            flags.append("exact_duplicate")
        sha = digest(path.read_bytes())
        photos.setdefault(sha, path)
        row.update(source_row=index, local_image=path.relative_to(folder).as_posix(),
                   source_sha256=sha, duplicate_of_row=duplicate, review=";".join(flags))
    return fields + EXTRA, rows, photos


def encode(path, sha):
    data = path.read_bytes()
    if digest(data) != sha:
        raise ValueError(f"Source changed: {path}")
    with Image.open(io.BytesIO(data)) as src:
        src.load()
        photo = ImageOps.exif_transpose(src).convert("RGB")
        photo.thumbnail((1080, 1080), Image.Resampling.LANCZOS)
        result = io.BytesIO()
        photo.save(result, format="WEBP", quality=82, method=4)
        return result.getvalue(), photo.size


def atomic_write(path, data):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        tmp.write(data)
    os.replace(tmp.name, path)


def write_csv(path, fields, rows):
    buf = io.StringIO(newline="")
    writer = csv.DictWriter(buf, fieldnames=fields)
    writer.writeheader()
    writer.writerows(rows)
    atomic_write(path, buf.getvalue().encode("utf-8"))


def convert(folder, photos):
    if not features.check("webp"):
        raise ValueError("Pillow was installed without WebP support")
    images = folder / "images"
    images.mkdir(exist_ok=True)
    results = {}
    for n, (sha, path) in enumerate(photos.items(), 1):
        target = images / (sha + ".webp")
        receipt = folder / "checksums" / (sha + ".txt")
        # Resume only verified outputs from this source and preset.
        if target.exists() and receipt.exists() and digest(target.read_bytes()) == receipt.read_text():
            checksum = receipt.read_text()
        else:
            data, size = encode(path, sha)
            with Image.open(io.BytesIO(data), formats=["WEBP"]) as check:
                check.load()
                if check.size != size:
                    raise ValueError(f"Dimension mismatch: {path}")
            checksum = digest(data)
            atomic_write(target, data)
            if digest(target.read_bytes()) != checksum:
                raise ValueError(f"Write verification failed: {target}")
            atomic_write(receipt, checksum.encode())
        results[sha] = dict(storage_path="images/" + target.name,
                            webp_bytes=target.stat().st_size, webp_sha256=checksum)
        if n % 50 == 0 or n == len(photos):
            print(f"Verified {n}/{len(photos)} images", flush=True)
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--audit", action="store_true", help="Only check matches and write audit.csv")
    args = parser.parse_args()
    source = args.source.resolve()
    out = (args.output or source.parent / "sprout-ready").resolve()
    if out.is_relative_to(source):
        raise ValueError("Choose a separate output folder outside the original archive")
    fields, rows, photos = match(source)
    out.mkdir(exist_ok=True, parents=True)
    write_csv(out / "audit.csv", fields, rows)
    print(f"Matched {len(rows)} records, {len(photos)} distinct photos, "
          f"{sum(bool(r['duplicate_of_row']) for r in rows)} duplicate records.")
    print("Output:", out)
    if args.audit:
        return
    (out / "checksums").mkdir(exist_ok=True)
    results = convert(out, photos)
    for row in rows:
        row.update(results[row["source_sha256"]])
    total = sum(item["webp_bytes"] for item in results.values())
    write_csv(out / "recipes.csv", fields, rows)
    write_csv(out / "review.csv", fields, [r for r in rows if r["review"]])
    summary = dict(records=len(rows), unique_images=len(results), webp_bytes=total,
                   duplicate_records=sum(bool(r["duplicate_of_row"]) for r in rows),
                   longest_edge=1080, quality=82)
    atomic_write(out / "summary.json", json.dumps(summary, indent=2).encode())
    print(f"Complete. Unique WebP files total {total / 1e6:.1f} MB.")
    if total >= 900_000_000:
        print("Review storage headroom before upload.")


if __name__ == "__main__":
    main()
