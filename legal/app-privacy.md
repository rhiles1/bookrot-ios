# App Privacy answers (App Store Connect)

Draft answers for the App Store Connect **App Privacy** ("nutrition label")
questionnaire. bookrot is local-only with no analytics, so the label is
**Data Not Collected**.

## Data collection

- **Do you or your third-party partners collect data from this app?** → **No.**

That single answer produces a "Data Not Collected" label. Rationale:

- No accounts, no sign-in, no servers.
- No analytics or crash-reporting SDKs.
- Screen Time / Family Controls data stays on-device as opaque tokens and is
  never transmitted to us (used only to provide the core feature).
- Purchases are processed by Apple; we never receive payment data.
- The name entered in onboarding is stored on-device only and not sent to us.

## Tracking

- **Do you use data to track users (ATT)?** → **No.** No IDFA, no cross-app/site
  tracking, no advertising.
  - This matches the privacy manifest: `NSPrivacyTracking = false`,
    empty `NSPrivacyTrackingDomains`, empty `NSPrivacyCollectedDataTypes`.

## Keep in sync

If a future version adds analytics, crash reporting, accounts, or any network
data collection, **update both** this label and the `PrivacyInfo.xcprivacy`
manifests (app + all three extensions) before submitting.

## Other submission privacy fields

- **Privacy Policy URL:** https://bookrot-six.vercel.app/privacy
- **License Agreement:** Apple standard EULA + our Terms of Use
  (https://bookrot-six.vercel.app/terms)
- **Support URL:** https://bookrot-six.vercel.app (support email `bookrot6@gmail.com`).
