# Roomy website

The public site for Roomy: the landing page, plus the support, privacy and terms
pages that the App Store listing needs. It is plain HTML, CSS and JavaScript with
no build step, no frameworks and no outside requests (no web fonts, analytics or
cookies), so it matches the app's "Data Not Collected" story.

```
web/
  index.html      landing page
  support.html    help and contact (App Store "Support URL")
  privacy.html    privacy policy (App Store "Privacy Policy URL")
  terms.html      terms of use
  404.html        not-found page
  assets/
    site.css      all styles; colours, type sizes and springs copied from the iOS code
    site.js       shared by every page: header, menu, reveals, feature index, pricing
    tour.js       landing page only: the working app preview in the phone
    icon.svg, icon-180.png, og.png (link preview image, 1200x630)
```

## Preview locally

Any static server works, for example:

```sh
cd web && python3 -m http.server 8000
```

Then open http://localhost:8000.

## Before launch: two settings in assets/site.js

At the top of `assets/site.js`:

- `APP_STORE_URL`: leave empty until the App Store listing is live. While it is
  empty, every store button reads "Coming soon" and shows a small note when
  tapped. Once it holds the listing's address, the buttons say "Download on the
  App Store" and link there. At that point you can swap in Apple's official
  "Download on the App Store" badge, following Apple's marketing guidelines.
- `SUPPORT_EMAIL`: the address people should write to. While it is empty, the
  support page says the email goes live with the App Store listing. Once set, a
  "Email support" button appears.

## Look, light and dark

The site follows the app's design (`ios/Shared/Theme.swift`, summarised in
`docs/02-brand.md`): black text on warm off-white, the reverse in dark; the
New York serif for headlines and the Roomy name, the system font for the rest;
thin outlines instead of shadows; black main buttons; and mint only for space
you can free, progress and selection. The colours are CSS variables at the top
of `assets/site.css`, one set for light and one for dark.

The page follows the visitor's light or dark setting. The sun and moon button
in the header switches it by hand; that choice is kept in the browser on that
device only (`localStorage`, key `roomy-theme`).

## Going back to the previous design

The site before this redesign is saved on the `pre-redesign-web` branch. To put
it back, run this from the repository root and commit:

```sh
git fetch origin && git checkout origin/pre-redesign-web -- web && git commit -m "Go back to the previous website design"
```

That only touches `web/`, so the app is not affected.

## The phone preview

The phone on the landing page is a small working copy of the app, drawn in HTML at
the iPhone's real size (393 x 852 points) and scaled to fit. It runs on a made-up
sample library (18,240 photos on a 128 GB iPhone), so nothing is uploaded or read.
Visitors can tap into each pile, change what's selected, hold a photo to look
closer, swipe the "On this day" deck, delete and see the Done screen, change
the scan range, scan again, and tap the ring or "iPhone storage" to open the
Storage sheet (from `StorageSheet.swift`). Scrolling the "How it works" section drives the phone from pile
to pile. The sample photos are SVG drawings made in `tour.js`, so there are no
image files. If a screen in the app changes, the matching part of `tour.js` and
`site.css` (marked with the SwiftUI view's name) is what to update.

Everything moving on the page respects the visitor's "reduce motion" setting.

## Prices

Prices live in the `prices` object in the pricing part of `assets/site.js` (India and US). The page
picks India for visitors in the Asia/Kolkata time zone or with an `-IN` language
setting, and US otherwise; visitors can switch. Keep these in step with App Store
Connect. The plans, locked on 12 Dec 2026: Pro for one person (monthly, yearly,
lifetime) and a separate Family plan for up to 6 people (yearly, lifetime), with
a 7-day free trial on both yearly plans in every country. Scanning and the first
1 GB of clearing are free. App Store Connect allows one introductory offer per
subscription per country, so the trial is the only offer.

## Shared header, footer and icons

Each page carries its own copy of the header, footer and the inline SVG icon
sprite, so a page works on its own with no build. If you change one of these,
change it on all five pages.

The logo is the app's mark (docs/brand/roomy-mark.svg): the storage ring with the
slice Roomy frees lifted out. The header and footer draw it inline so the slice can
lift once on load. `assets/icon.svg` and `icon-180.png` are the app icon, and the
sprite also keeps the Classic icon (`i-logo-classic`) for the "Two app icons" item.

## Hosting

The app already links to `https://srikarnarra16.github.io/roomy/privacy.html`
for the privacy policy, so GitHub Pages on this repository is the simplest fit.

- **GitHub Pages** serves only from the repository root or `/docs` on a branch,
  or from a GitHub Actions workflow. Pages for a private repository needs a paid
  GitHub plan; on a free plan the repository has to be public. With Pages turned
  on (Settings > Pages > Source: GitHub Actions), add
  `.github/workflows/pages.yml` with:

  ```yaml
  name: Deploy website
  on:
    push:
      branches: [main]
      paths: ["web/**"]
    workflow_dispatch:
  permissions:
    contents: read
    pages: write
    id-token: write
  concurrency: { group: pages, cancel-in-progress: true }
  jobs:
    deploy:
      runs-on: ubuntu-latest
      environment: { name: github-pages, url: "${{ steps.deploy.outputs.page_url }}" }
      steps:
        - uses: actions/checkout@v4
        - uses: actions/upload-pages-artifact@v3
          with: { path: web }
        - id: deploy
          uses: actions/deploy-pages@v4
  ```

- **Cloudflare Pages or Netlify** work with a private repository on their free
  plans: connect the repository, leave the build command empty and set the
  output directory to `web`. If you use one of these, or a custom domain, update
  the privacy and support links in the app (`AppLinks` in the iOS code) to match.

The App Store's "Support URL" should be the `support.html` page, and the
"Privacy Policy URL" the `privacy.html` page.
