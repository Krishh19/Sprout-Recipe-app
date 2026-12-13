"""Verify the Sprout migration. --apply removes only backed-up old JPEGs and uploads WebPs."""
import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request, build_opener

from stage_sprout_archive import WORK, PROJECT, READY, records, run
from upload_sprout_archive import NoRedirect, BUCKET

OLD = "mbhceqllbamrwlsiimgu"
ROOT = WORK.parent
SQL = """select name,(metadata->>'size')::bigint as bytes,metadata->>'eTag' as etag,
version from storage.objects where bucket_id='recipe-images' order by name"""


def storage(ref, path, key, names=None):
    url = f"https://{ref}.supabase.co/storage/v1/{path}"
    body = None if names is None else json.dumps({"prefixes": names}).encode()
    req = Request(url, data=body, method="GET" if names is None else "DELETE",
                  headers={"apikey": key, "Content-Type": "application/json"})
    with build_opener(NoRedirect()).open(req, timeout=120) as res:
        return json.loads(res.read())


def server_key(ref):
    keys = json.loads(subprocess.check_output(
        ["supabase", "projects", "api-keys", "--project-ref", ref, "--reveal", "-o", "json"]))
    return next(k["api_key"] for k in keys if k["type"] == "secret")


def remaining(snapshot):
    if (ROOT / "supabase/.temp/project-ref").read_text().strip() != OLD:
        raise SystemExit("Unexpected old project link.")
    live = json.loads(subprocess.check_output(
        ["supabase", "db", "query", "--linked", "-o", "json", SQL], cwd=ROOT))["rows"]
    if any(snapshot.get(row["name"]) != row for row in live):
        raise SystemExit("Old bucket contains unexpected or changed files. Stopping.")
    return [r["name"] for r in live]


def verify():
    if PROJECT != "gdjjgambusdqvjbunfuf" or BUCKET != "recipe-images":
        raise SystemExit("Unexpected migration target.")
    snapshot = {r["name"]: r for r in json.loads((WORK / "inventory.json").read_bytes())["rows"]}
    if len(snapshot) != 4236:
        raise SystemExit("Unexpected snapshot.")
    originals = READY.parent / "archive" / "image_for _cuisines" / "data"
    for name, row in snapshot.items():
        path = originals / name
        if path.resolve().parent != originals.resolve() or not name.lower().endswith((".jpg", ".jpeg")):
            raise SystemExit("Unexpected original filename.")
        data = path.read_bytes()
        etag = hashlib.md5(hashlib.md5(data).digest()).hexdigest() + "-1"
        if len(data) != row["bytes"] or etag != row["etag"].strip('"'):
            raise SystemExit(f"Original checksum mismatch: {name}")
    expected = {r["id"]: r["storage_path"] for r in records()}
    if len(expected) != 4225 or len(set(expected.values())) != 3500:
        raise SystemExit("Unexpected archive counts.")
    for path in set(expected.values()):
        sha = Path(path).stem
        checksum = (READY / "checksums" / (sha + ".txt")).read_text().strip()
        if hashlib.sha256((READY / path).read_bytes()).hexdigest() != checksum:
            raise SystemExit(f"WebP checksum mismatch: {path}")
    live = run("select jsonb_object_agg(id,storage_path) as mapping from public.recipes")
    if live[0]["mapping"] != expected:
        raise SystemExit("The fresh recipe mappings have changed.")
    print("Originals, optimized images and database mappings verified.", flush=True)
    return snapshot


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    snapshot = verify()
    names = remaining(snapshot)
    print(len(names), "old JPEGs remaining.", flush=True)
    if not args.apply:
        return
    storage(PROJECT, "bucket", server_key(PROJECT))
    if names:
        key = server_key(OLD)
        bucket = storage(OLD, "bucket/" + BUCKET, key)
        if bucket["id"] != BUCKET:
            raise SystemExit("Unexpected storage bucket.")
        for i in range(0, len(names), 100):
            storage(OLD, "object/" + BUCKET, key, names[i:i+100])
        if remaining(snapshot):
            raise SystemExit("Old objects still present. Rerun to resume.")
    print("Old bucket confirmed empty. Starting fresh upload.", flush=True)
    subprocess.run([sys.executable, "-B", str(ROOT / "tool/upload_sprout_archive.py"),
                    "--apply"], check=True)


if __name__ == "__main__":
    try:
        main()
    except HTTPError as exc:
        if exc.code == 402:
            sys.exit("Supabase quota restriction active (402). Stopping.")
        raise
