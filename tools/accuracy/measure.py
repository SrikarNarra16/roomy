"""Runs Roomy's blurry, dark and look-alike rules on ./photos and prints precision and recall.

The numbers mirror ios/RoomyCore/Sources/RoomyCore/BestShot.swift and Similarity.swift. Keep them in sync.
"""
import csv, io, json, os, sys
import numpy as np
from PIL import Image, ImageFilter

BLURRY_BELOW, SHARPEST_AREA_BELOW = 60.0, 120.0
DARK_BELOW, NIGHT_HIGHLIGHTS_AT_LEAST, HIGHLIGHT_LEVEL = 0.06, 0.002, 200
HASH_THRESHOLD = 6
MIN_SIDE_FOR_BLUR = 320


def gray512(img):
    img = img.convert("L")
    scale = min(1.0, 512 / max(img.size))
    w, h = max(int(img.width * scale), 3), max(int(img.height * scale), 3)
    return np.asarray(img.resize((w, h), Image.BILINEAR), dtype=np.int64)


def lap_var(g):
    c = g[1:-1, 1:-1]
    lap = g[:-2, 1:-1] + g[2:, 1:-1] + g[1:-1, :-2] + g[1:-1, 2:] - 4 * c
    return float(lap.astype(np.float64).var())


def sharpest_area(g, grid=4):
    h, w = g.shape
    ch, cw = h // grid, w // grid
    if ch < 3 or cw < 3:
        return lap_var(g)
    return max(lap_var(g[gy * ch:(gy + 1) * ch, gx * cw:(gx + 1) * cw]) for gy in range(grid) for gx in range(grid))


def dhash(img):
    g = np.asarray(img.convert("L").resize((9, 8), Image.BILINEAR), dtype=np.int64)
    bits = (g[:, :8] > g[:, 1:]).flatten()
    return sum(1 << i for i, b in enumerate(bits) if b)


def is_blurry(sharp, area):
    return sharp < BLURRY_BELOW and area < SHARPEST_AREA_BELOW


def is_dark(bright, highlights):
    return bright < DARK_BELOW and highlights < NIGHT_HIGHLIGHTS_AT_LEAST


def score(rows, pile):
    tp = sum(1 for r in rows if r["pile"] == pile and r["label"] and r["flagged"])
    fp = sum(1 for r in rows if r["pile"] == pile and not r["label"] and r["flagged"])
    fn = sum(1 for r in rows if r["pile"] == pile and r["label"] and not r["flagged"])
    n = sum(1 for r in rows if r["pile"] == pile)
    p = tp / (tp + fp) if tp + fp else float("nan")
    rc = tp / (tp + fn) if tp + fn else float("nan")
    return n, tp, fp, fn, p, rc


def lookalike_test(images):
    """Makes realistic near copies (small crop, re-save, slight exposure change) and checks the hash
    pairs them, while different photos stay apart."""
    hashes, same, diff = [], 0, 0
    pairs_found = pairs_total = false_pairs = 0
    for img in images:
        w, h = img.size
        crop = img.crop((int(w * .03), int(h * .03), int(w * .97), int(h * .97)))
        buf = io.BytesIO(); crop.save(buf, "JPEG", quality=70); near = Image.open(buf)
        near = Image.eval(near, lambda v: min(255, int(v * 1.08)))
        d = bin(dhash(img) ^ dhash(near)).count("1")
        pairs_total += 1
        pairs_found += d <= HASH_THRESHOLD
        hashes.append(dhash(img))
    for i in range(len(hashes)):
        for j in range(i + 1, len(hashes)):
            diff += 1
            false_pairs += bin(hashes[i] ^ hashes[j]).count("1") <= HASH_THRESHOLD
    return pairs_found, pairs_total, false_pairs, diff


def main(folder="photos"):
    manifest = json.load(open(os.path.join(folder, "manifest.json")))
    rows, images = [], []
    for m in manifest:
        try:
            img = Image.open(os.path.join(folder, m["file"]))
            img.load()
        except Exception as e:
            print("skip", m["file"], e, file=sys.stderr)
            continue
        g = gray512(img)
        sharp, area = lap_var(g), sharpest_area(g)
        bright = float(g.mean()) / 255
        highlights = float((g >= HIGHLIGHT_LEVEL).mean())
        low_res = max(img.size) < MIN_SIDE_FOR_BLUR
        flagged = (not low_res and is_blurry(sharp, area)) if m["pile"] == "blurry" else is_dark(bright, highlights)
        rows.append({"file": m["file"], "category": m["category"], "pile": m["pile"], "label": m["label"],
                     "flagged": flagged, "sharpness": round(sharp, 1), "sharpest_area": round(area, 1),
                     "brightness": round(bright, 4), "highlights": round(highlights, 5)})
        if len(images) < 120:
            images.append(img.convert("RGB"))
    with open("results.csv", "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
        w.writeheader(); w.writerows(rows)
    print(f"{'pile':10} {'photos':>6} {'right':>6} {'wrong':>6} {'missed':>6} {'precision':>9} {'recall':>7}")
    for pile in ("blurry", "dark"):
        n, tp, fp, fn, p, rc = score(rows, pile)
        print(f"{pile:10} {n:6} {tp:6} {fp:6} {fn:6} {p:9.2f} {rc:7.2f}")
    found, total, false_pairs, diff = lookalike_test(images)
    print(f"look-alike near copies paired: {found}/{total}; different photos wrongly paired: {false_pairs}/{diff}")


if __name__ == "__main__":
    main(*(sys.argv[1:2] or []))
