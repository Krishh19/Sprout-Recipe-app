"""Reduce Sprout's recipe bucket without changing any recipe URL.

Run from the repo with Python 3.14 and Pillow 12.2.0. Default is backup
and preview. --apply writes only verified candidates. Rerun to resume.
Keep .sprout-images outside Flutter build output and out of source control.
"""
import argparse
import hashlib
import io
import json
import os
import subprocess
import sys
import uuid
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import quote
from urllib.request import HTTPRedirectHandler, Request, build_opener

ROOT = Path(__file__).resolve().parents[1]
WORK = ROOT / ".sprout-images"
sys.path.insert(0, str(WORK / "packages"))
from PIL import Image, ImageOps

PROJECT = "mbhceqllbamrwlsiimgu"
BASE = f"https://{PROJECT}.supabase.co/storage/v1/object"
SQL = """select name,(metadata->>'size')::bigint as bytes,
metadata->>'eTag' as etag,version from storage.objects
where bucket_id='recipe-images' order by bytes desc,name"""


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def inventory():
    if (ROOT / "supabase/.temp/project-ref").read_text().strip() != PROJECT:
        raise SystemExit("Link the Sprout project before taking an inventory.")
    result = subprocess.check_output(
        ["supabase", "db", "query", "--linked", "-o", "json", SQL], cwd=ROOT
    )
    return json.loads(result)["rows"]


def client():
    config = dict(line.split("=", 1) for line in (ROOT / ".env").read_text().splitlines()
                  if line.startswith("SUPABASE_") and "=" in line)
    key = config["SUPABASE_SERVICE_ROLE_KEY"].strip().strip("\"'")
    headers = {"apikey": key}
    if key.startswith("eyJ"):
        headers["Authorization"] = "Bearer " + key
    opener = build_opener(NoRedirect())

    def transfer(name, data=None):
        path = quote(name, safe="/")
        if any(p in ("", ".", "..") for p in name.split("/")):
            raise ValueError("Unsafe storage path")
        if data is None:
            url = f"{BASE}/authenticated/recipe-images/{path}?verify={uuid.uuid4().hex}"
            req = Request(url, headers=headers)
        else:
            req = Request(f"{BASE}/recipe-images/{path}", data=data, method="PUT",
                          headers={**headers, "Content-Type": "image/jpeg",
                                   "Cache-Control": "max-age=3600"})
        with opener.open(req, timeout=60) as response:
            return response.read()
    return transfer


def original_matches(data, row):
    if len(data) != row["bytes"]:
        return False
    # Single-part S3 multipart ETags hash the binary MD5 digest.
    md5 = hashlib.md5(data)
    return row["etag"].strip('"') in (
        md5.hexdigest(), hashlib.md5(md5.digest()).hexdigest() + "-1"
    )


def compress(data):
    with Image.open(io.BytesIO(data), formats=["JPEG"]) as image:
        photo = ImageOps.exif_transpose(image).convert("RGB")
        photo.thumbnail((1080, 1080), Image.Resampling.LANCZOS)
        output = io.BytesIO()
        photo.save(output, format="JPEG", quality=83, optimize=True, progressive=True,
                   icc_profile=image.info.get("icc_profile"))
        result = output.getvalue()
        with Image.open(io.BytesIO(result), formats=["JPEG"]) as check:
            check.load()
            if check.size != photo.size:
                raise ValueError("Unexpected dimensions")
        return result


def save_new(path, data):
    if not path.exists():
        tmp = path.with_suffix(".part")
        with tmp.open("wb") as file:
            file.write(data)
            file.flush()
            os.fsync(file.fileno())
        tmp.replace(path)
    if path.read_bytes() != data:
        raise ValueError(f"Local verification failed for {path}")


def optimize(rows, transfer, apply=False):
    backups = WORK / "originals"
    backups.mkdir(parents=True, exist_ok=True)
    total = sum(r["bytes"] for r in rows)
    planned = total
    changes = []
    for row in rows:
        name = row["name"]
        if row["bytes"] <= 500_000 or not name.lower().endswith((".jpg", ".jpeg")):
            continue
        path = backups / (str(uuid.UUID(row["version"])) + ".jpg")
        data = path.read_bytes() if path.exists() else transfer(name)
        if not original_matches(data, row):
            raise ValueError(f"Original does not match inventory: {name}")
        save_new(path, data)
        smaller = compress(data)
        if len(smaller) < len(data) * 0.90:
            changes.append((name, path, hashlib.sha256(smaller).digest()))
            planned -= len(data) - len(smaller)
    print(f"{len(changes)} candidates. Projected bucket: {total:,} -> {planned:,} bytes")
    if not apply:
        return
    if planned >= 950_000_000:
        raise SystemExit("Insufficient projected savings. No uploads made.")
    for index, (name, path, digest) in enumerate(changes, 1):
        original = path.read_bytes()
        smaller = compress(original)
        if hashlib.sha256(smaller).digest() != digest:
            raise ValueError("Local data changed during run")
        current = transfer(name)
        if current == smaller:
            continue
        if current != original:
            raise ValueError(f"Concurrent change, stopping at {name}")
        transfer(name, smaller)
        if transfer(name) != smaller:
            raise ValueError(f"Upload verification failed for {name}. Original at {path}")
        print(f"Verified {index}/{len(changes)}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    WORK.mkdir(exist_ok=True)
    snapshot = WORK / "inventory.json"
    if not snapshot.exists():
        save_new(snapshot, json.dumps({"rows": inventory()}).encode())
    rows = json.loads(snapshot.read_bytes())["rows"]
    optimize(rows, client(), args.apply)
    if args.apply:
        current = inventory()
        if {r["name"] for r in current} != {r["name"] for r in rows}:
            raise ValueError("Bucket file list changed. Check inventory.")
        print("Confirmed bucket bytes:", sum(r["bytes"] for r in current))


if __name__ == "__main__":
    try:
        main()
    except HTTPError as e:
        if e.code == 402:
            sys.exit("Supabase Storage is restricted (402). Resume after quota reset.")
        raise
