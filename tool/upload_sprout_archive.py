"""Resume the fresh project upload once Supabase lifts the storage restriction."""
import argparse
import csv
import hashlib
import json
import re
import subprocess
from concurrent.futures import ThreadPoolExecutor
from urllib.error import HTTPError
from urllib.request import build_opener, HTTPRedirectHandler, Request

from stage_sprout_archive import PROJECT, READY, run

BASE = f"https://{PROJECT}.supabase.co/storage/v1"
BUCKET = "recipe-images"


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def request(path, method="GET", body=None, mime="application/json", public=False):
    headers = {} if public else {"apikey": secret}
    if body is not None:
        headers["Content-Type"] = mime
    req = Request(BASE + path, data=body, headers=headers, method=method)
    with build_opener(NoRedirect()).open(req, timeout=90) as response:
        return response.read()


def upload(pair):
    path, checksum = pair
    data = (READY / path).read_bytes()
    if hashlib.sha256(data).hexdigest() != checksum:
        raise ValueError(f"Changed local file: {path}")
    key = f"/{BUCKET}/{path}"
    try:
        current = request("/object/authenticated" + key)
    except HTTPError as exc:
        if exc.code not in (400, 404):
            raise
        if exc.code == 400 and b"not found" not in exc.read().lower():
            raise
        request("/object" + key, "POST", data, "image/webp")
    else:
        if current != data:
            raise ValueError(f"Conflicting remote file, refusing to overwrite: {path}")
    if request("/object/public" + key, public=True) != data:
        raise ValueError(f"Remote verification failed: {path}")


def main():
    global secret
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    targets = {}
    with (READY / "recipes.csv").open(encoding="utf-8-sig", newline="") as src:
        for row in csv.DictReader(src):
            if row["duplicate_of_row"] or not row["ingredients"].strip():
                continue
            path = row["storage_path"]
            if not re.fullmatch(r"images/[a-f0-9]{64}\.webp", path):
                raise ValueError(path)
            if targets.setdefault(path, row["webp_sha256"]) != row["webp_sha256"]:
                raise ValueError("Conflicting checksums")
    if len(targets) != 3500:
        raise ValueError("Unexpected manifest")
    total = sum((READY / path).stat().st_size for path in targets)
    print(len(targets), "images,", total, "bytes", flush=True)
    if not args.apply:
        return
    keys = json.loads(subprocess.check_output(["supabase", "projects", "api-keys",
                      "--project-ref", PROJECT, "--reveal", "-o", "json"]))
    secret = next(k["api_key"] for k in keys if k["type"] == "secret")
    buckets = json.loads(request("/bucket"))
    existing = next((b for b in buckets if b["id"] == BUCKET), None)
    if existing is None:
        request("/bucket", "POST", json.dumps(dict(id=BUCKET, name=BUCKET, public=True,
                file_size_limit=5242880, allowed_mime_types=["image/webp"])).encode())
    elif not existing["public"]:
        raise ValueError("Existing bucket is private")
    with ThreadPoolExecutor(max_workers=4) as pool:
        for index, _ in enumerate(pool.map(upload, targets.items(), buffersize=8), 1):
            if index % 50 == 0:
                print(index, "verified", flush=True)
    # Only publish rows whose files were verified in this run.
    paths = json.dumps(sorted(targets))
    sql = f"""with published as (
        update public.recipes set image_status='verified',
        image_url='{BASE}/object/public/{BUCKET}/' || storage_path
        where data_source='cuisines.csv'
        and storage_path in (select jsonb_array_elements_text('{paths}'::jsonb))
        returning id)
        select count(*) as verified from published;"""
    result = run(sql)
    if result[0]["verified"] != 4225:
        raise ValueError(result)
    print("Verified and linked 4,225 recipes.")


if __name__ == "__main__":
    try:
        main()
    except HTTPError as error:
        if error.code == 402:
            raise SystemExit("Supabase quota restriction still active (402). No links published.")
        raise
