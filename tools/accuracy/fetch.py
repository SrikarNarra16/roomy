"""Downloads openly licensed photos from Wikimedia Commons into ./photos with a manifest of licences.

Each category gives a label. Only photos under CC0, CC BY or CC BY-SA, or in the public domain, are kept.
"""
import argparse, json, os, sys, time, urllib.parse, urllib.request

API = "https://commons.wikimedia.org/w/api.php"
UA = "RoomyAccuracyCheck/1.0 (photo-quality research)"

# category -> (pile, label). label True means Roomy should suggest it.
CATEGORIES = {
    "Out-of-focus photographs": ("blurry", True),
    "Motion blur": ("blurry", True),
    "Bokeh": ("blurry", False),              # sharp subject, soft background: must be kept
    "Quality images of people": ("blurry", False),
    "Macro photographs": ("blurry", False),  # tiny sharp area
    "Underexposed photographs": ("dark", True),
    "Night photographs": ("dark", False),    # dark but intended: must be kept
    "Low-key photography": ("dark", False),
}
OPEN = ("cc0", "cc-by", "cc by", "public domain", "pd")


def api(params):
    params = {**params, "format": "json"}
    req = urllib.request.Request(API + "?" + urllib.parse.urlencode(params), headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def category_files(cat, limit):
    out, cont = [], {}
    while len(out) < limit * 3:
        data = api({"action": "query", "generator": "categorymembers", "gcmtitle": "Category:" + cat,
                    "gcmtype": "file", "gcmlimit": 50, "prop": "imageinfo",
                    "iiprop": "url|extmetadata|mime", "iiurlwidth": 1600, **cont})
        for page in (data.get("query", {}).get("pages", {}) or {}).values():
            info = (page.get("imageinfo") or [{}])[0]
            if info.get("mime") not in ("image/jpeg", "image/png"):
                continue
            meta = info.get("extmetadata", {})
            licence = meta.get("LicenseShortName", {}).get("value", "")
            if not licence.lower().startswith(OPEN):
                continue
            out.append({"title": page["title"], "url": info.get("thumburl") or info["url"],
                        "licence": licence, "author": meta.get("Artist", {}).get("value", ""),
                        "source": info.get("descriptionurl", "")})
        cont = data.get("continue")
        if not cont:
            break
    return out[:limit]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--per-category", type=int, default=25)
    ap.add_argument("--out", default="photos")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    manifest = []
    for cat, (pile, label) in CATEGORIES.items():
        files = category_files(cat, args.per_category)
        print(f"{cat}: {len(files)} files", file=sys.stderr)
        for i, f in enumerate(files):
            name = f"{pile}_{'pos' if label else 'neg'}_{cat.replace(' ', '_')}_{i:03d}.jpg"
            path = os.path.join(args.out, name)
            if not os.path.exists(path):
                req = urllib.request.Request(f["url"], headers={"User-Agent": UA})
                with urllib.request.urlopen(req, timeout=60) as r, open(path, "wb") as fh:
                    fh.write(r.read())
                time.sleep(0.2)
            manifest.append({**f, "file": name, "pile": pile, "label": label, "category": cat})
    with open(os.path.join(args.out, "manifest.json"), "w") as fh:
        json.dump(manifest, fh, indent=1)
    print(f"{len(manifest)} photos saved", file=sys.stderr)


if __name__ == "__main__":
    main()
