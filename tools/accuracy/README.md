# Roomy accuracy check on real photos

Measures how often Roomy's blurry, dark and look-alike rules are right on openly licensed photos from
Wikimedia Commons. It mirrors the Swift math exactly (512px grayscale, Laplacian variance, sharpest of
16 areas, bright-pixel share, 64-bit difference hash). It needs only Python 3 with numpy and Pillow.

    python3 fetch.py --per-category 40      # downloads about 200 photos and their licences into ./photos
    python3 measure.py                      # prints precision and recall for each pile, and writes results.csv

What it can't check, because those models only run on an Apple device:
- Apple's aesthetics score, which Roomy uses as an extra "keep it" signal for blurry and dark shots.
  Results here are therefore a worst case: on a phone, more good-looking photos are kept.
- Vision feature prints for look-alikes. The look-alike test here uses the difference-hash fallback only.

Labels come from the Commons category each photo was taken from, so a few labels will be wrong.
Look through `results.csv` before trusting a single number.
