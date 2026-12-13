"""Stage the verified local archive in the isolated Sprout project."""
import argparse
import csv
import json
import re
import subprocess
from pathlib import Path
from urllib.parse import unquote, urlsplit
from uuid import UUID

WORK = Path(__file__).resolve().parents[1] / ".sprout-images"
FRESH = WORK / "fresh"
PROJECT = "gdjjgambusdqvjbunfuf"
READY = Path.home() / "Downloads/Compressed/sprout-ready"


def clean(s):
    return " ".join(s.split()).strip(" ,")


def ingredient_key(line):
    text = line.lower().split(",")[0].strip()
    text = re.sub(r"^[\d./¼½¾\s–-]+", "", text)
    units = (r"tablespoons?|teaspoons?|tsp|tbsp|cups?|grams?|gms?|kg|g|ml|litres?|pinch|"
             r"sprigs?|cloves?|inches|inch|pieces?|bunch|handful|small|medium|large")
    text = re.sub(r"^(?:(?:" + units + r")\b\s*(?:of\s+)?)+", "", text)
    return clean(re.sub(r"[()/]", " ", text))


def classify(label, ingredients):
    words = " ".join(ingredients).lower()
    meat = (r"\b(chicken|mutton|meat|prawns?|shrimps?|fish|salmon|tuna|sardines?|"
            r"anchov(?:y|ies)|bacon|lamb|beef|pork|turkey|crab|lobster|squid|seafood|"
            r"keema|murgh|gosht|chorizo|ham)\b")
    if "non veg" in label.lower() or re.search(meat, words):
        return "non-veg"
    if "eggetarian" in label.lower() or re.search(r"\beggs?\b", words):
        return "egg"
    return "veg"


def records():
    links = json.loads((WORK / "links.json").read_bytes())["rows"]
    ids = {unquote(urlsplit(x["image_url"]).path.split("/")[-1]): str(UUID(x["id"])) for x in links}
    with (READY / "recipes.csv").open(encoding="utf-8-sig", newline="") as src:
        for r in csv.DictReader(src):
            if r["duplicate_of_row"]:
                continue
            path = r["storage_path"]
            if not re.fullmatch(r"images/[0-9a-f]{64}\.webp", path):
                raise ValueError(path)
            rid = ids[Path(r["local_image"]).name]
            title = clean(r["name"])
            ingredients = [clean(x) for x in r["ingredients"].splitlines()]
            ingredients = [x for x in ingredients if x and not x.endswith(":")
                           and not x.lower().startswith("for ")]
            keys = list(dict.fromkeys(filter(None, map(ingredient_key, ingredients))))
            steps = [clean(x) for x in re.split(r"\n+|(?<=\.)\s*(?=[A-Z])", r["instructions"]) if clean(x)]
            if not keys or not steps:
                print("Held for review:", r["source_row"], title)
                continue
            minutes = re.fullmatch(r"Total in (\d+) M", r["prep_time"])
            cuisine = re.sub(r"\s+recipes?$", "", clean(r["cuisine"]), flags=re.I)
            yield dict(id=rid, title=title, slug=re.sub("[^a-z0-9]+", "-", title.lower()).strip("-")+"-"+rid,
                       description=clean(r["description"]), ingredients=ingredients, cleaned_ingredients=keys,
                       instructions=steps, total_time_mins=(int(minutes[1]) or None) if minutes else None,
                       cuisine=cuisine or None, course=clean(r["course"]) or None,
                       diet=classify(r["diet"], ingredients), image_source=r["image_url"],
                       storage_path=path, data_source="cuisines.csv")


def run(sql):
    if (FRESH / "supabase/.temp/project-ref").read_text().strip() != PROJECT:
        raise SystemExit("Wrong project link")
    path = FRESH / "batch.sql"
    path.write_text(sql, encoding="utf-8")
    result = subprocess.run(["supabase", "db", "query", "--linked", "--workdir", str(FRESH),
                             "-f", str(path), "-o", "json"], capture_output=True)
    if result.returncode:
        sys.exit(result.stderr.decode(errors="replace")[-700:])
    return json.loads(result.stdout)["rows"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    data = list(records())
    if len(data) != 4225 or len({r["id"] for r in data}) != len(data):
        raise SystemExit("Unexpected dataset count")
    print(len(data), "recipes,", len({r["storage_path"] for r in data}), "unique images", flush=True)
    if not args.apply:
        return
    cols = ",".join(data[0])
    for start in range(0, len(data), 300):
        batch = json.dumps(data[start:start+300], ensure_ascii=False)
        if "$sprout$" in batch:
            raise ValueError("Invalid SQL delimiter")
        payload = "$sprout$" + batch + "$sprout$"
        sql = f"""with added as (
          insert into public.recipes ({cols})
          select {cols} from jsonb_populate_recordset(null::public.recipes,{payload}::jsonb)
          on conflict(id) do nothing returning id)
          select count(*) from added;"""
        print(start, run(sql), flush=True)
    print(run("select count(*) as recipes,count(distinct storage_path) as images from public.recipes;"))


if __name__ == "__main__":
    main()
