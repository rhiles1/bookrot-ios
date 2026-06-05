# bookrot — v1 App Store Publish To-Do

Everything standing between today's build and a live App Store listing. Items are
grouped by type and flagged by priority:

- 🟥 **Blocker** — cannot submit / will be rejected without it.
- 🟧 **Required** — needed for a complete, review-safe submission.
- 🟩 **Polish** — strongly wanted for v1 quality, not a hard gate.
- ⬜ **Deferred** — out of v1 scope, listed so we don't lose it.

> Items you listed off the dome are tagged **(your list)**. Everything else is
> what I'd add.

---

## 0. Where we are right now (snapshot)

**Built:** M0–M4 + M6 + M8 essentials, M2 Screen Time core (auth, picker,
shield, burn-down), reader + earning, bundled library, onboarding funnel,
two-step opaque shield, Home/Library/Settings, reading streak.

**Not built / mock:**
- **Payments (M7) are a mock** — `PaywallScreen` shows hardcoded tier cards; there
  is **no real StoreKit** (no `Products.storekit`, no `Product.products`, no
  purchase/restore, no `Transaction` entitlement check). `AppConfig.hardPaywall`
  exists but nothing is actually gated by an `entitlementActive` flag.
- **EPUB/.txt import (M5) not built** (see §8 — decide if v1 or deferred).
- **No privacy manifest** (`PrivacyInfo.xcprivacy`).
- **Test content still bundled** (the "Exceedingly… Long Title" dummy book).
- Developer/admin controls (add/zero minutes, grant session, App Group probe) are
  visible in Settings → Developer in all builds.

---

## 1. Hard gates (do these or you can't ship)

- [ ] 🟥 **Family Controls *Distribution* entitlement approved for all 4 bundle IDs.**
  The dev entitlement got us building; App Store/TestFlight distribution needs the
  approved entitlement on `talos.bookrot`, `.bookrotMonitor`, `.bookrotShield`,
  `.bookrotShieldAction`. Confirm each App ID has the capability + the distribution
  provisioning profile includes `com.apple.developer.family-controls`. Verify by
  shipping a build to **TestFlight** (internal) and confirming shielding still works.
- [ ] 🟥 **Wire up real payments (M7).** See §2 — this is the biggest remaining task.
- [ ] 🟥 **Enforce the paywall gate.** Implement `entitlementActive` from StoreKit and
  actually block the earn/shield loop behind it (with `hardPaywall = true`), per spec.
- [ ] 🟥 **Add `PrivacyInfo.xcprivacy` (privacy manifest)** to the app + extensions,
  declaring required-reason API use (UserDefaults `CA92.1`, file timestamp if used),
  and "no tracking / no data collected." Apple rejects new submissions without it.
- [ ] 🟥 **Privacy Policy URL + Terms (EULA) URL**, publicly hosted and linked from the
  paywall and Settings (App Review 3.1.2 requires both on subscription paywalls).
- [ ] 🟥 **Remove all test/dummy content & developer cheats from the shipping build**
  (see §5 easter-egg + §6 content). A user-reachable "add free minutes" button is a
  guideline risk; gate behind the easter egg AND/OR compile out in Release.
- [ ] 🟥 **Active agreements in App Store Connect**: Paid Apps agreement signed,
  banking + tax forms complete (required before IAP can go live).

---

## 2. Payments / StoreKit 2 (M7) — the big one

**Products** (reconcile IDs — code currently uses `com.bookrot.*` while the app
bundle is `talos.bookrot`; product IDs don't need to match the bundle prefix but
must match between code and App Store Connect):
- `com.bookrot.monthly` — auto-renewable, $19.99/mo, no trial
- `com.bookrot.yearly` — auto-renewable, $99.99/yr, **3-day free trial** (intro offer)
- `com.bookrot.lifetime` — non-consumable, $399.99

- [ ] 🟥 Create `Products.storekit` config file; define the 3 products + the yearly
  intro offer; select it in the Run scheme for local testing.
- [ ] 🟥 Build a `StoreController` (StoreKit 2): `Product.products(for:)`, `purchase()`,
  `Transaction.currentEntitlements`, and a `Transaction.updates` listener.
- [ ] 🟥 Replace the mock `PaywallScreen` prices with **live product data** (localized
  price, period, and trial terms pulled from `Product`, not hardcoded).
- [ ] 🟥 **Restore Purchases** button (App Review requires it) — buy → delete →
  reinstall → restore → unlocked.
- [ ] 🟥 Paywall compliance copy (3.1.2): price, billing period, "auto-renews unless
  cancelled," what the trial converts to, and visible **Terms (EULA)** + **Privacy
  Policy** links. "No payment due now" reassurance for the trial.
- [ ] 🟧 Subscription management deep link (`Settings` → Manage Subscription) and a
  manage/restore entry in Settings, not just onboarding.
- [ ] 🟧 Handle edge states: purchase pending/ask-to-buy, failed/cancelled, already
  subscribed, offline, refunded/expired (revoke access on next launch).
- [ ] 🟧 App Store Connect: create the subscription group, the 3 products, localized
  metadata, a review screenshot per product, and the intro offer; submit IAPs **with**
  the app binary (new apps must submit them together).
- [ ] 🟩 Decide whether lifetime non-consumable + auto-renewables can co-exist cleanly
  in entitlement logic (treat lifetime as permanent unlock).

---

## 3. Legal, privacy & compliance

- [ ] 🟥 **Privacy Policy** (hosted) — covers Screen Time data staying on-device,
  no third-party sharing, no tracking.
- [ ] 🟥 **Terms of Use / EULA** (Apple's standard EULA link is acceptable, or custom).
- [ ] 🟥 **App Privacy "nutrition label"** in App Store Connect — for a local-only app
  with no analytics this is "**Data Not Collected**." Keep it accurate if you add
  analytics later.
- [ ] 🟥 **Export compliance**: set `ITSAppUsesNonExemptEncryption = NO` in Info.plist
  (assuming only standard HTTPS) to skip the per-submission encryption question.
- [ ] 🟧 **App Review notes**: explain bookrot is *individual* device management for
  focus/productivity (the allowed Family Controls use), how the earn→unlock loop works,
  and a quick way for the reviewer to test earning. Note Screen Time needs a real device.
- [ ] 🟩 **Account deletion** — N/A (no accounts; local only). Make sure App Privacy and
  copy reflect "no sign-in." Don't accidentally add account language.
- [ ] 🟩 Confirm **no ATT/IDFA**, no analytics SDKs, no third-party SDKs in extensions
  (keeps privacy label clean and extensions thin).

---

## 4. App Store Connect listing & assets

- [ ] 🟥 **App icon** — 1024×1024 marketing icon, no alpha/transparency; all required
  sizes present in the asset catalog.
- [ ] 🟥 **Screenshots** — 6.9" (and 6.5" if needed) iPhone sizes; show onboarding,
  reader/earning, the shield, and the dashboard. (Screen Time shield must be captured
  on device.)
- [ ] 🟥 **Listing metadata** — name, subtitle, promotional text, description,
  keywords, **Support URL**, Marketing URL (optional), primary/secondary category
  (Productivity or Education), **age rating** questionnaire.
- [ ] 🟧 **Support URL + support email surfaced** — see §5 (your list item #4).
- [ ] 🟩 App preview video (optional) — can reuse onboarding footage.
- [ ] 🟩 "What's New" text for 1.0.

---

## 5. Product polish & UX

- [ ] 🟧 **(your list) Wire up payments** — covered in §2.
- [ ] 🟧 **(your list) Add video to onboarding step 1 & step 2** — produce/encode short
  muted looping clips, bundle as assets, autoplay with a static poster fallback, and
  make sure they don't bloat the binary or stutter on older devices.
- [ ] 🟩 **(your list) Improve onboarding screens / animations** — polish transitions,
  haptics, and any rough screens; verify the projection math screens still read well.
- [ ] 🟧 **(your list) Add a support email** — surface in Settings ("Contact support" →
  mailto with prefilled device/app-version) and use the same address for the App Store
  Connect Support URL.
- [ ] 🟧 **(your list) Hide developer tools behind an easter egg** — e.g. tap the
  "Reset balance at midnight" label 5× to reveal the Developer section. **Plus:** make
  the minute-granting/admin controls `#if DEBUG` or otherwise unavailable in Release so
  users can't grant themselves free time (cheat = guideline + product risk).
- [ ] 🟧 **Empty/edge states**: no books, mid-grant app backgrounding, zero balance,
  notification permission denied, Screen Time auth revoked later.
- [ ] 🟩 **Dynamic Type / accessibility** pass on the reader (large text shouldn't break
  layout); VoiceOver labels on key controls.
- [ ] 🟩 **Polished launch screen** and first-run experience.
- [ ] 🟩 Confirm the bottom-bar chapter button / right-edge immersion tap zone feel
  right on device (from the last change).

---

## 6. Content cleanup

- [ ] 🟥 **Remove the dummy "Exceedingly… Long Title" test book** from the bundled
  library before release.
- [ ] 🟧 **Fix Moby-Dick front-matter leakage** (Etymology / "Transcriber's Notes"
  bleeding into a chapter) — flagged during ingestion.
- [ ] 🟧 Spot-check the whole bundled library for stray Gutenberg artifacts, broken
  chapter splits, and correct titles/authors/covers.
- [ ] 🟩 Confirm only **public-domain** translations/texts ship (BSB/KJV/ASV/WEB for
  Bible; Gutenberg for the rest) — no copyrighted translations.

---

## 7. QA, testing & TestFlight

- [ ] 🟥 **End-to-end on a physical iPhone**: fresh install → onboarding → paywall →
  (sandbox) purchase → earn by reading → apps unshield → burn down → re-shield.
- [ ] 🟥 **TestFlight build** (internal, then external) — proves distribution signing +
  the Family Controls distribution entitlement actually work outside dev.
- [ ] 🟧 **Sandbox purchase testing** for all 3 products, the 3-day trial, and restore.
- [ ] 🟧 Device/OS matrix: oldest supported (iOS 17.4) + current, a small and large
  device.
- [ ] 🟧 Verify **no debug logging / no developer tab** in the Release configuration.
- [ ] 🟩 Crash/stability soak: leave a grant session running, background/foreground,
  cross midnight (reset on/off).

---

## 8. Deferred / decide scope for v1

- [ ] ⬜ **EPUB/.txt import (M5)** — in the original plan but not built. Decide: ship v1
  bundled-library-only and add import in 1.1, **or** build it now. (Leaning: defer; it's
  a meaningful chunk and not needed to prove the core loop.)
- [ ] ⬜ Accounts / iCloud sync, per-app budgets, deeper anti-cheat, Android — explicitly
  out of v1 per spec.
- [ ] ⬜ Localization beyond English.

---

## Open decisions for you

1. **EPUB import in v1 or 1.1?** (recommend 1.1)
2. **Prices** — confirm $19.99/mo · $99.99/yr · $399.99 lifetime, and that the 3-day
   trial is yearly-only.
3. **Privacy policy / support hosting** — where? (a simple hosted page works; I can
   stand one up.)
4. **Easter egg gesture** — "tap Reset-at-midnight label 5×" as proposed, or somewhere
   else? And should admin minute controls be DEBUG-only even behind the egg?
