# bookrot — App Store Connect fix pack (rejection 1.0 build 6)

Submission ID: 0866dcfa-1b23-400e-b49c-6c629e151342
Three issues, all metadata / IAP-submission (the binary is fine — no new build required).

---

## TL;DR — what to do (in order)

1. **Create + submit the 3 In-App Purchases** with the exact product IDs below, each with an App Review screenshot. (Fixes **2.1(b)**.)
2. **Set the Privacy Policy URL field** in App Store Connect and **add a Terms of Use link in the App Description**. (Fixes **3.1.2(c)** metadata.)
3. **Replace the App Description** with the version below that clearly states a subscription is required and lists prices/lengths. (Fixes **2.3.2** and the rest of **3.1.2(c)**.)
4. Attach the IAPs to the **1.0 build 6** version and **resubmit** (reuse the existing build).

You do NOT need to upload a new binary. The paywall already shows title/length/price + working Terms & Privacy links, and https://bookrot-six.vercel.app/privacy and /terms both return HTTP 200.

---

## 1) In-App Purchases — Guideline 2.1(b)

App Store Connect → **Monetization → In-App Purchases / Subscriptions**.

The IDs MUST match the binary exactly (the app queries these — a typo = "products not found"):

| Product | Type | Product ID | Price | Duration | Intro offer |
|---|---|---|---|---|---|
| Monthly | Auto-Renewable Subscription | `com.bookrot.monthly` | $7.99 | 1 month | none |
| Yearly | Auto-Renewable Subscription | `com.bookrot.yearly` | $49.99 | 1 year | **7-day free trial** |
| Lifetime | Non-Consumable | `com.bookrot.lifetime` | $99.99 | one-time | n/a |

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

Pick the apps that eat your day — social, games, whatever pulls you in — and bookrot keeps them locked. To unlock screen time, you read. Tap passages as you read public-domain classics and bank real minutes you can spend on the apps you blocked. Stop reading and the timer runs down; the apps lock again until you earn more.

HOW IT WORKS
- Choose the apps to block using Apple Screen Time.
- Read classics — Pride and Prejudice, Moby-Dick, Frankenstein, Sherlock Holmes and hundreds more, all included.
- Each passage you read banks screen-time minutes.
- Spend those minutes on your blocked apps. Run out, and they lock again.

FEATURES
- A library of 300+ public-domain books with covers and summaries
- Tap-to-earn reading that credits screen time minute by minute
- Daily reading streaks, progress tracking, and an excerpt of the day
- Bionic reading, light/dark themes, and an immersive reader
- Built on Apple Screen Time / Family Controls — your data stays on your device

SUBSCRIPTION REQUIRED
bookrot requires a subscription or one-time purchase to unlock the app and the screen-time earning features:
- Yearly — $49.99/year, with a 7-day free trial
- Monthly — $7.99/month
- Lifetime — $99.99 one-time purchase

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
3. Open a book and tap passages to bank minutes; the balance pill updates. Blocked apps unlock once the balance is at least 1 minute and re-lock as minutes are spent.

Subscriptions: Yearly $49.99/yr (7-day free trial), Monthly $7.99/mo, Lifetime $99.99 one-time. The paywall shows title, length, price, Restore Purchases, and links to Terms of Use and Privacy Policy.

Privacy Policy: https://bookrot-six.vercel.app/privacy
Terms of Use: https://bookrot-six.vercel.app/terms
Contact: bookrot6@gmail.com
```

---

## 5) Resubmit

1. On the **1.0 (build 6)** version page, under **In-App Purchases and Subscriptions**, click the "+" and add all 3 products (they ride along with this submission).
2. Save the new Description, Privacy Policy URL, keywords, and Review notes.
3. Confirm screenshots are still attached (6.5" iPhone + 13" iPad).
4. **Add for Review → Submit.**

If App Store Connect refuses to reuse build 6 for the IAP submission, bump the build number in Xcode and re-archive (no code change needed) — but normally reusing the build is fine.

---

## Files for upload
- IAP review screenshot (iPhone): `assets/appstore/paywall-iphone65.png`
- IAP review screenshot (iPad, optional): `assets/appstore/paywall-ipad13.png`
- Listing screenshots: `assets/appstore/iphone65/*.png`, `assets/appstore/ipad13/*.png`
