# bookrot — App Store Connect fix pack (rejection 1.0 build 6)

Submission ID: 0866dcfa-1b23-400e-b49c-6c629e151342
Three issues, all metadata / IAP-submission. NOTE: since this was written, the app moved to scroll-to-read earning and the new pricing (Monthly $2.99, Yearly $29.99 with 7-day trial, Lifetime removed) — upload a **new build** (bump the build number, re-archive) so the binary matches the two-product lineup, and follow the pricing update in section 0.

---

## TL;DR — what to do (in order)

1. **Apply the pricing update in section 0** (Monthly $2.99, Yearly $29.99 + 7-day trial, Lifetime removed), then **create + submit the 2 subscription IAPs** with the exact product IDs below, each with an App Review screenshot. (Fixes **2.1(b)**.)
2. **Set the Privacy Policy URL field** in App Store Connect and **add a Terms of Use link in the App Description**. (Fixes **3.1.2(c)** metadata.)
3. **Replace the App Description** with the version below that clearly states a subscription is required and lists prices/lengths. (Fixes **2.3.2** and the rest of **3.1.2(c)**.)
4. Attach the IAPs to the **1.0 build 6** version and **resubmit** (reuse the existing build).

You do NOT need to upload a new binary. The paywall already shows title/length/price + working Terms & Privacy links, and https://bookrot-six.vercel.app/privacy and /terms both return HTTP 200.

---

## 0) PRICING UPDATE (do this in App Store Connect)

The app now sells **two** products — Monthly $2.99 and Yearly $29.99 (7-day free
trial). The Lifetime IAP is gone. In App Store Connect:

1. **Monetization → Subscriptions → bookrot group → Monthly** (`com.bookrot.monthly`):
   set the price to **$2.99 / month**. If prompted how to apply it, choose to
   apply the lower price to **existing subscribers too** (price decreases roll
   out to everyone automatically).
2. **Yearly** (`com.bookrot.yearly`): set the price to **$29.99 / year**. Keep
   the introductory offer exactly as is: **Free, 1 week (7 days), new subscribers**.
3. **Lifetime** (`com.bookrot.lifetime`): remove it from sale — if it was never
   approved, delete it under **Monetization → In-App Purchases**; if it went
   live, set it to **Removed from Sale**. Do **not** attach it to the version
   submission. (Anyone who already bought it keeps access; the app honors the
   entitlement.)
4. Replace the **App Description** with the updated version in section 3 below
   (it lists the new prices and no longer mentions Lifetime).
5. Retake the IAP review screenshot from the new paywall build and re-upload it
   for both subscription products (`assets/appstore/paywall-iphone65.png`) — the
   screenshot must show the current prices/tiers.

---

## 1) In-App Purchases — Guideline 2.1(b)

App Store Connect → **Monetization → In-App Purchases / Subscriptions**.

The IDs MUST match the binary exactly (the app queries these — a typo = "products not found"):

| Product | Type | Product ID | Price | Duration | Intro offer |
|---|---|---|---|---|---|
| Monthly | Auto-Renewable Subscription | `com.bookrot.monthly` | $2.99 | 1 month | none |
| Yearly | Auto-Renewable Subscription | `com.bookrot.yearly` | $29.99 | 1 year | **7-day free trial** |

- Put Monthly + Yearly in **one subscription group** (e.g. "bookrot").
- Yearly intro offer: **Free, 1 week**, new subscribers.
- For each product fill **Display Name**, **Description**, **Review Screenshot**, and **Review Notes**.

**Review Screenshot to upload for every product** (the paywall showing the products):
`assets/appstore/paywall-iphone65.png`  (1242×2688)

**Per-product Review Notes** (paste):
> This purchase is offered on the paywall after onboarding and is also reachable from Settings. It unlocks the full app (reading + the Screen Time earn/spend loop). Screenshot attached shows the purchase screen with price, duration, trial terms, Restore Purchases, and links to Terms of Use and Privacy Policy.

Set each product's status to **Ready to Submit**, then attach them to the version (step 4) so they submit *with* the app.

---

## 2) Subscription metadata links — Guideline 3.1.2(c)

In App Store Connect:

- **App Information → Privacy Policy URL (or the version's Privacy Policy field):**
  `https://bookrot-six.vercel.app/privacy`
- **Terms of Use (EULA):** the App Description below includes a functional Terms link. Optionally also paste a custom EULA under **App Information → License Agreement**; the live page is `https://bookrot-six.vercel.app/terms`.

In-app requirement is already met: the paywall shows subscription **title, length, price**, **Restore Purchases**, and functional **Terms** + **Privacy Policy** links (also in Settings).

---

## 3) App Description — Guidelines 2.3.2 + 3.1.2(c)

Paste this as the **Description** (it clearly states a purchase is required, lists prices/lengths, includes the auto-renew disclosure, and has functional Terms + Privacy links):

```
bookrot turns reading into the key that unlocks your phone.

Pick the apps that eat your day — social, games, whatever pulls you in — and bookrot keeps them locked. To unlock screen time, you read. Just read and scroll through public-domain classics — every passage you read past banks real minutes you can spend on the apps you blocked. Stop reading and the timer runs down; the apps lock again until you earn more.

HOW IT WORKS
- Choose the apps to block using Apple Screen Time.
- Read classics — Pride and Prejudice, Moby-Dick, Frankenstein, Sherlock Holmes and hundreds more, all included.
- Each passage you read banks screen-time minutes.
- Spend those minutes on your blocked apps. Run out, and they lock again.

FEATURES
- A library of 300+ public-domain books with covers and summaries
- Scroll-to-earn reading that credits screen time minute by minute as you read
- Daily reading streaks, progress tracking, and an excerpt of the day
- Bionic reading, light/dark themes, and an immersive reader
- Built on Apple Screen Time / Family Controls — your data stays on your device

SUBSCRIPTION REQUIRED
bookrot requires a subscription to unlock the app and the screen-time earning features:
- Yearly — $29.99/year, with a 7-day free trial
- Monthly — $2.99/month

Payment is charged to your Apple Account at confirmation of purchase. Subscriptions automatically renew unless canceled at least 24 hours before the end of the current period; your account is charged for renewal within 24 hours prior to the end of the period. Manage or cancel anytime in your App Store account settings. Any unused portion of a free trial is forfeited when you purchase a subscription.

Terms of Use (EULA): https://bookrot-six.vercel.app/terms
Privacy Policy: https://bookrot-six.vercel.app/privacy
```

Other listing fields:

- **Subtitle (30 char max):** `Read to unlock your apps`
- **Promotional text (170 max):** `Lock the apps that waste your time. Earn them back by reading classics — minute for minute. 300+ free books included.`
- **Keywords (100 char max):** `read,reading,books,screen time,focus,app blocker,habit,classics,productivity,distraction,limit`
- **Support URL:** `https://bookrot-six.vercel.app/`
- **Marketing URL (optional):** `https://bookrot-six.vercel.app/`

---

## 4) App Review Information notes (paste into the version's "Notes" field)

```
bookrot blocks user-selected apps via Apple Screen Time (Family Controls) until the user earns screen-time minutes by reading. Shielding and the DeviceActivity/threshold behavior only function on a physical device, not in the Simulator.

To review the core loop:
1. Complete onboarding and subscribe (or use the attached IAP review screenshot for the purchase screen).
2. In Settings, grant Screen Time access and choose apps to block.
3. Open a book and read — passages credit minutes as you scroll past them (the passage highlights and the balance pill updates). Blocked apps unlock once the balance is at least 1 minute and re-lock as minutes are spent. Scrolling faster than a human reading pace (1500 wpm) does not credit.

Subscriptions: Yearly $29.99/yr (7-day free trial), Monthly $2.99/mo. The paywall shows title, length, price, Restore Purchases, and links to Terms of Use and Privacy Policy.

Privacy Policy: https://bookrot-six.vercel.app/privacy
Terms of Use: https://bookrot-six.vercel.app/terms
Contact: bookrot6@gmail.com
```

---

## 5) Resubmit

1. On the version page, under **In-App Purchases and Subscriptions**, click the "+" and add the 2 subscription products (they ride along with this submission). Do not attach the retired Lifetime product.
2. Save the new Description, Privacy Policy URL, keywords, and Review notes.
3. Confirm screenshots are still attached (6.5" iPhone + 13" iPad).
4. **Add for Review → Submit.**

If App Store Connect refuses to reuse build 6 for the IAP submission, bump the build number in Xcode and re-archive (no code change needed) — but normally reusing the build is fine.

---

## Files for upload
- IAP review screenshot (iPhone): `assets/appstore/paywall-iphone65.png`
- IAP review screenshot (iPad, optional): `assets/appstore/paywall-ipad13.png`
- Listing screenshots: `assets/appstore/iphone65/*.png`, `assets/appstore/ipad13/*.png`
