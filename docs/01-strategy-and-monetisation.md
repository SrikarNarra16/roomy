# Roomy — strategy and monetisation (v0.1, 2026-12-11)

Working name **Roomy** ("make room for new memories"). Trademark, domain and store-name checks are still open.
Chosen by Srikar on 2026-12-11 for biggest audience + easiest build.

## The market (third-party estimates, not company figures)
- Cleanup (Codeway/Deep Flow): ~$11M/mo (Airbridge) to ~$15M/mo (GetAppNiche, Dec 2026), ~2M downloads/mo,
  4.7★ from 737K ratings; weekly plans $5.95–$11.99, yearly $29.99; ~3,800 active Meta ads.
- Swipewipe: started 2022 as a side project by a designer + one developer; 25M+ downloads by Aug 2026;
  ~$1M/mo App Store estimate; acquired by MWM in June 2024 (exit precedent).
- Weekly plans dominate the category: $200–$600/yr at weekly prices (onebuckapps, Sep 2026).

## What users hate (review analyses; sources are competitors, so treat as directional)
- Free trials that turn into charges fast; weekly billing mistaken for a one-time price; hard cancellation.
- Scare screens ("storage critical", "virus"), fake "junk" numbers that free little real space.
- Paywalled delete after a free scan; broad tracking (most leaders declare tracking linked to you).

## Platform rules that shape the product
- Apple Guideline 4.3(b) (tightened June 2026): no apps "indistinguishable from what's already widely available".
  Dozens of new cleaners launched in 2026, so Roomy must be visibly different, not a reskin.
- Apple 2.3 / Google Play Deceptive Behavior: no fake system-junk, RAM or virus claims. We only measure what we
  can actually free (photo/video bytes), and say so.

## Positioning: "The honest phone cleaner."
1. **No weekly subscriptions. No scare screens. No tracking.** Privacy label target: "Data Not Collected".
   Everything runs on the phone; photos never leave it.
2. **Smart, not just swipe.** On-device AI picks the best shot in each burst/similar set, spots blurry and
   accidental photos, and finds screenshots that have expired (boarding passes, OTPs, QR codes, receipts,
   forwarded "good morning" images).
3. **Shows real money saved.** "You can stay on your 50 GB iCloud plan" — bytes turned into iCloud/Google One
   cost avoided.
4. **A daily 60-second ritual.** "On this day" swipe deck, streaks, home-screen widget.
5. **Shareable Storage Recap.** "I freed 12.4 GB with Roomy" cards — free organic growth.
6. **Design** that beats the category: native SwiftUI and Jetpack Compose, fluid card physics, haptics.

## Plans
| | Free | Roomy Pro (one person) | Roomy Family (up to 6 people) |
|---|---|---|---|
| Price (India) | ₹0 | ₹99/mo · ₹499/yr (7-day trial) · ₹999 lifetime | ₹799/yr (7-day trial) · ₹1,799 lifetime |
| Price (US) | $0 | $4.99/mo · $19.99/yr (7-day trial) · $39.99 lifetime | $29.99/yr (7-day trial) · $59.99 lifetime |
| Full scan + storage view | yes | yes | same as Pro |
| Smart piles and best-shot picks (see everything Roomy found) | yes | yes | same as Pro |
| Swipe review (all photos, On This Day) | yes | yes | same as Pro |
| Clearing: delete from piles, look-alikes and the deck | first 1 GB, once | unlimited | same as Pro |
| Video compression, Live Photo → still | within the same 1 GB | unlimited | same as Pro |
| Storage Recap share card, streaks, widget | yes | yes + themes | same as Pro |
| Alternate app icons, themes | – | yes | same as Pro |
| Family Sharing | – | no, for one person | yes, organiser plus 5 |

India prices are set by hand (not auto-converted): ₹99/mo is below Spotify ₹139 and Netflix mobile ₹149;
₹499/yr (≈ ₹42/mo) is the hero plan. Apple's price includes 18% GST. 7-day trials convert better in South Asia
than 3-day ones (appsops.store). Other countries use Apple's price tiers based on the US prices. No weekly plan,
ever.

**Pricing locked (12 Dec 2026).** Pro is for one person: Family Sharing is off on all three Pro products. Roomy
Family is its own plan with Family Sharing on, for the buyer plus up to 5 family members, yearly or paid once,
with no monthly option. Pro Yearly and Family Yearly both start with a 7-day free trial in every country, India
included; the earlier ₹299 first-year offer is dropped. Both yearly plans sit in one subscription group (Family
Yearly is the top level, then Pro Yearly, then Pro Monthly), so moving from Pro to Family is an upgrade that
starts at once, and one trial per person covers both. Family Lifetime is a second one-time purchase; Apple has
no upgrade price between one-time purchases, so a Pro Lifetime owner who wants Family pays the Family Lifetime
price. The first 1 GB of free cleaning is unchanged. Product ids: `com.srikarnarra.roomy.pro.{monthly,yearly,
lifetime}` and `com.srikarnarra.roomy.family.{yearly,lifetime}`.

## Competitors (App Store, Dec 2026)
| | Rating | Weekly | Yearly (US) | India | Top complaint |
|---|---|---|---|---|---|
| Cleanup (Codeway) | 4.6 / 782K | $5.95–$11.99 | $29.99 | ₹199–₹1,199/wk, ₹1,299/yr | weekly price, huge groups, crashes |
| Swipewipe (MWM) | 4.7 / 105K | $3.99–$9.99 | $29.99 | ₹99–₹999/wk, ₹2,349/yr | growing free-tier wait timers |
| Smart Cleaner (Skyrocket) | 4.4 / 10K | $3.99–$4.99 | $19.99 | – | misses screenshots/duplicates |
| Cleaner Kit (BPMobile) | 4.4 / 356K | yes | – | – | no video preview before delete |

Roomy answers each: no weekly plans, no timers, review in groups of ≤50 with full photo/video preview,
system delete dialog (Recently Deleted keeps 30 days), no vault/charging/speed-test gimmicks.
**Free scan, paid clean (decided 12 Dec 2026).** Anyone can install, scan, see the storage view and every pile,
and mark photos. Clearing needs Pro or a yearly plan's 7-day free trial. Because "paywalled delete after a free
scan" is a known complaint, Roomy keeps it honest: the scan and its numbers are real and fully free, the plans
open only when someone taps to clear (with what they were clearing, like "Clear 24 screenshots and free 1.2 GB"),
there's always a clear close button, no timers or scare copy, and if they start the trial the clear carries on
by itself with iOS's own delete prompt. The plans also show once at the end of the introduction, with "Not now".

**First 1 GB of cleaning free (decided 12 Dec 2026).** So people see Roomy free real space before they're asked
to pay, everyone can delete, compress and make stills until 1 GB in total is freed. It's counted once per person,
not per day, from room actually freed by completed deletes and compressions made without Pro. The count is kept in
the keychain as well as the app's settings, so deleting and reinstalling Roomy doesn't reset it (erasing the phone
or a new phone without a backup does). Home, Settings and the review screens show what's left ("760 MB of free
cleaning left"). When a clear would go past the limit, the plans open honestly, saying how much is left, and offer
to clear just the items that still fit. Prices and plans are unchanged. Rules in `Tier.swift` and
`FreeAllowance.swift`, tested in `TierTests` and `FreeAllowanceTests`.

## Illustrative numbers (not a forecast)
At 30k downloads/month, 4% paying, ~$15 net per payer-year ≈ $18k/yr run-rate gained each month of cohorts.
Category leaders earn far more mainly by buying ads; we start organic and add paid ads once LTV is known.

## Growth plan
1. TikTok / Reels / Shorts: "swiping through my 2019 camera roll", "I freed 30 GB in 5 minutes" (the format
   that is native to this category). Srikar + student creators.
2. Storage Recap share cards with a link to the app.
3. ASO: "photo cleaner", "storage cleaner", "delete duplicate photos", "free up space", "no subscription cleaner".
4. Reddit/forums where people ask for an honest cleaner (r/iphone, r/apple, r/android) within community rules.
5. Product Hunt; press angle: "the cleaner with no weekly subscription and no tracking".
6. Later: Apple Search Ads and Meta once paid conversion and refunds are measured.

## Exit angle
Utility studios (MWM, Codeway, MacPaw, Bending Spoons-style buyers) buy apps with strong organic installs and ratings.
