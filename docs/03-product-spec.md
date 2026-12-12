# Roomy — product spec, v1

## Core loop
Open → instant storage ring ("You can make 8.4 GB of room") → pick a smart pile or start the swipe deck →
review → confirm delete (system confirmation, items go to Recently Deleted / Trash for 30 days) → celebrate
with room made + Recap card.

## v1 features
1. **Onboarding**: 3 screens, photo permission (full or limited handled gracefully), first scan with live progress.
2. **Home**: storage ring showing free space ("26% free": free in mint, what Roomy can free in pale mint beside
   it, used in a neutral grey), photo library size, reclaimable; a memories card under the storage rows (today
   in past years, else this week in past years, else this month in an earlier year, else the latest earlier
   month); smart piles with counts and sizes, daily deck, streak. The storage rows show only the device's
   free space; the total Roomy has freed lives in Settings ("Room made with Roomy") and the storage view.
   The Scan button (and Command-R, the widget and Siri) opens a full-screen scan: the newest photos stream
   past under a mint beam, the ring fills with the real scan progress while the room found counts up, and six
   pile tiles fill with a light tap as photos land in them. It ends with a ripple and what it found ("2.1 GB
   more than before" or "Up to date"), then returns home. A quick rescan holds for 0.8 s after the scan
   ends, a long one 1.6 s; nothing waits on a timer. Hide keeps the scan going on home; Stop ends it.
   Reduce Motion keeps the rows still and fades instead. A pull to refresh keeps the scan on the home screen.
3. **Smart piles** (on-device):
   - Similar & duplicates (feature-print clustering) with best-shot auto-pick (aesthetics + sharpness + faces open).
   - Blurry & accidental (low sharpness, pocket shots, very dark).
   - Screenshots, with "expired" sub-pile (OCR: boarding pass, OTP, QR, receipt, ticket older than 30 days).
   - Large videos (sorted by size) + compress (HEVC) with before/after size.
   - Live Photos → convert to still (saves the video half).
   - Forwards: greeting images, memes and quotes saved from chats. A candidate is a still photo with no
     location, not a screenshot or Live Photo, at most 2048 px on its long side (chat apps shrink what they
     send). On-device text recognition then needs greeting words ("Good morning", "Happy Diwali", "Shubh
     prabhat"...) or 2+ lines of 6 to 45 words (a meme or quote). Long text like a notice is left alone, and
     so are photos of people with no text. All are marked in the review, so one tap clears them; clearing
     counts toward the free 1 GB like any delete. Sits third on home, after look-alikes and blurry.
4. **Swipe deck**: all photos, by month/year, or "On this day". Left = delete pile, right = keep, up = favourite.
   Undo. Batch confirm.
5. **Review & confirm**: grid of everything marked, total size, one confirm → system delete dialog.
6. **Recap**: share card (room made, photos reviewed, streak); no personal photos on the card by default.
7. **Pro** (free scan, paid clean): scanning, the storage view, piles, smart picks and the swipe deck are free,
   and so is the first 1 GB of cleaning (once per person, kept across reinstalls). After that, deleting,
   compressing and making stills need Pro or a yearly plan's 7-day free trial. Pro is for one person;
   Family is the same Pro shared with up to 6 people (yearly or paid once). A clear bigger than what's left opens
   the plans with what was being cleared and how much free cleaning is left, offers to clear just what fits, and
   carries on after purchase. Restore purchases, redeem code,
   manage subscription link. Rules in `ios/Roomy/Store/Tier.swift`, tested in `TierTests`.
8. **Widget**: room you can make today / streak; quick launch into deck.
9. **Settings**: iCloud/Google One plan reminder, haptics, theme, alternate icons, privacy page.

## Extras that set Roomy apart (in v1, chosen so they don't slow launch)
1. **Camera Roll Wrapped**: a Spotify-Wrapped-style story of your year in photos, built on the phone
   (photos taken, busiest day, top months, selfie and screenshot share, places from photo locations,
   room made). Shareable cards with no private photos unless you pick them.
2. **Time Machine deck**: swipe any month or year, or "On this day", with a scrubber.
3. **Best-shot AI**: in every burst or look-alike set, Roomy keeps the sharpest, best-composed shot with eyes open.
4. **Expired screenshots**: finds old boarding passes, OTPs, tickets, QR codes, receipts and delivery updates.
5. **Cloud bill check**: shows whether freeing space keeps you on a cheaper iCloud or Google One plan.
6. **Live progress**: Live Activity and Dynamic Island on iPhone, ongoing notification on Android, while scanning or compressing.
7. **Interactive widgets** and **Shortcuts / Siri** ("Clean my screenshots").
8. **Protected memories**: favourites, hidden items and photos you mark "keep forever" are never suggested.
9. **Private photos**: finds photos of ID documents and cards (Aadhaar, PAN, passport, driving licence,
   voter ID, bank cards, account details) and offers to move them to the Hidden album, which Photos locks with
   Face ID. Text is read on the phone; screenshots and chat-saved photos reuse the text already read, and other
   photos are read again carefully only when Vision says they look like a document. Every rule needs two
   signals (a title and a field, or a number whose check digit is valid plus words that go with it: Verhoeff
   for Aadhaar, Luhn for cards), so a chat that says "link your Aadhaar" isn't flagged. Thumbnails are blurred
   until shown. All are marked; "Not private" drops them for good. Hiding is free and doesn't count toward
   the free 1 GB, because it frees no room. Nothing is deleted, and a private photo never goes in the one-tap
   Forwards pile. Rules in `PrivateDocs` (Swift and Kotlin), tested in both.
10. **Space forecast**: "Full in about 47 days at your photo pace". The pace is the size of the photos and
   videos still in the library from the last 90 days (or the scan range, or the library's age, if shorter),
   divided by those days, so what you cleared doesn't count. Needs 4 weeks of history and a scan range of at
   least 4 weeks; under 1 MB a day counts as not growing. Home shows it under the storage line only when it's
   6 months or less (red at 30 days or less); the storage view always says it in a sentence, including that
   apps grow too. Rules in `SpaceForecast` (Swift and Kotlin), tested in both.
11. **Sunday tidy**: a short weekly pile of the last 7 days' look-alike extras and screenshots, at most 60
   (look-alikes first). Home shows a "Sunday tidy" row from Saturday to Monday when there's something in it.
   Look-alike extras come marked, because the best shot is kept; screenshots wait for a tap. Clearing goes
   through the usual gate and counts toward the free 1 GB. An opt-in local reminder (off by default, switch in
   the tidy and in Settings) comes every Sunday at 10 am with generic text, and opens the tidy (roomy://tidy).
   Rules in `WeeklyTidy` (Swift and Kotlin), tested in both.

## Later (v1.x)
Private vault, contacts merge, natural-language photo search, family-shared libraries, Apple Watch streak.

## Not in v1
Contacts merge, email cleanup, vault, cloud sync, accounts, ads, analytics SDKs.

## Quality bars
- First scan of 20k photos: results stream within 2 s; full similarity pass in background, battery-aware.
- Never delete without the OS confirmation; never touch hidden/locked albums.
- 60 fps swipe on mid-range Android; Dynamic Type / font scale; VoiceOver/TalkBack; reduce-motion respected.

## Added after the competitor study (Dec 2026)
- **Videos:** look-alike/duplicate videos by comparing key frames; every video plays in review before delete.
- **Small batches:** review groups capped at 50 items; never a single "delete 20,000" prompt.
- **Bursts and selfies:** bursts collapse to the best frame; selfies get their own pile.
- **On This Day:** daily deck from this date in past years, streak, home-screen widget.
- **Out of scope on purpose:** contacts/email cleaning, photo vault, charging animations, speed tests.
