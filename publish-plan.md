# bookrot — v1 Publish Plan

Phased plan to take bookrot from today's build to a live App Store listing.
Companion to `publish-todo.md` (the full checklist). We execute one phase at a
time; do not advance until a phase's items are done.

> **Entitlement note:** The Family Controls entitlement is now approved
> **account-wide** (single Apple form, not per-bundle-ID). Remaining proof is a
> TestFlight build where shielding still works (tracked in Phase 6).

---

## Phase 1 — Real payments  ← IN PROGRESS

Wire real StoreKit 2 and enforce the paywall gate.

- StoreKit 2 `SubscriptionStore`: load products, purchase, restore,
  `Transaction.updates` listener, entitlement from `Transaction.currentEntitlements`.
- Local `Products.storekit` config for development/testing (final prices below).
- Replace the mock paywall's hardcoded prices with live product data.
- **Restore Purchases** + a manage-subscription entry (paywall + Settings).
- Implement and **enforce `entitlementActive`** so the earn/shield loop is gated
  (`AppConfig.hardPaywall = true`).
- Wire paywall legal links to the eventual Privacy/Terms URLs (decide URL scheme now).

**Confirmed v1 pricing:**
| Product | Type | Price | Trial |
|---|---|---|---|
| `com.bookrot.monthly` | auto-renewable | $7.99 / month | — |
| `com.bookrot.yearly` | auto-renewable | $49.99 / year | **7-day free trial** |
| `com.bookrot.lifetime` | non-consumable | $99.99 once | — |

---

## Phase 2 — Required / legal (write now, host in Phase 4)

- `PrivacyInfo.xcprivacy` privacy manifest (app + extensions; required-reason APIs; no tracking).
- Privacy Policy + Terms of Use / EULA written as text in the repo (not deployed yet).
- Export-compliance flag `ITSAppUsesNonExemptEncryption = NO`.
- Draft App Privacy "nutrition label" answers ("Data Not Collected").

---

## Phase 3 — Polish

- **Easter egg:** tap "Reset at midnight" 5× to reveal the Developer section. Dev
  tools behave exactly as today, just hidden by default.
- **Dummy long-title book** gated by the dev-tools toggle (shown only when dev
  tools are on).
- Support email surfaced in Settings (prefilled mailto).
- Onboarding video (steps 1 & 2) + onboarding screen/animation polish.

---

## Phase 4 — Public website

- Small **Next.js** site in this repo under `web/`, **excluded from the app
  binary** (Xcode targets don't reference it).
- Hosts Privacy Policy + Terms + landing/support, deployed (Railway).
- Plug live URLs into the paywall/Settings links.

---

## Phase 5 — More books

- Ingest the additional titles via the existing pipeline.
- Fix content issues (Moby-Dick front-matter leak) + library spot-check.

---

## Phase 6 — Submission & ship

- App Store Connect: Paid Apps agreement + banking/tax (do early, in parallel).
- Create real products/offers with final pricing; submit IAPs with the binary.
- Screenshots, listing metadata, keywords, category, age rating, support URL.
- App Privacy nutrition label entered in App Store Connect.
- **TestFlight** build — verify Screen Time shielding works under distribution signing.
- App Review notes (individual-productivity Family Controls use case).
- Final QA pass; confirm no test/dev content reachable in Release.
