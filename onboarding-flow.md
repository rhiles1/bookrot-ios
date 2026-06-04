# bookrot — Onboarding Flow

Reference list of every onboarding step. Use the **Name** column to direct changes,
e.g. "move *The good news* before *The hard truth*" or "add a page after *Reading time*".

Order is driven by the case order in `bookrot/Onboarding/OnboardingStep.swift`
(`OnboardingStep.allCases`). The progress bar = current index / total steps.

| # | Name | Code case | What it does |
|---|------|-----------|--------------|
| 1 | Welcome | `welcome` | App intro: "Earn your screen time by reading." Get started. |
| 2 | What is bookrot | `whatIsBookrot` | 3-row explainer: apps stay locked → read to earn time → unlock & scroll. |
| 3 | Your name | `name` | Text field; personalizes later copy. |
| 4 | Your goals | `goals` | Multi-select: what they're hoping for. |
| 5 | Phone time | `hours` | Slider, hours/day on phone (feeds the projections). |
| 6 | Reading time | `reading` | Slider, minutes/day they read now. |
| 7 | How it works | `howItWorks` | Info step after the sliders: read a passage → bank minutes → apps open. |
| 8 | Your apps | `apps` | Multi-select specific apps (TikTok, Instagram, …). |
| 9 | Why hard to quit | `reason` | Multi-select reasons it's hard to put the phone down. |
| 10 | How it feels | `feeling` | Multi-select how heavy use leaves them feeling. |
| 11 | The hard truth | `projection` | Days/year + waking-years-of-life lost at their phone pace. |
| 12 | The good news | `bookGoodNews` | Books/year they'd read by earning that time back. |
| 13 | What you've tried | `tried` | Multi-select things they've already attempted. |
| 14 | Social proof | `socialProof` | Rating + testimonials ("you're in good company"). |
| 15 | The science | `science` | "Quitting is hard — replace the habit instead." |
| 16 | Screen Time permission | `screenTimePermission` | Asks for Family Controls access (real call gated until entitlement is live). |
| 17 | App picker | `appPicker` | Pick which apps to lock (real FamilyActivityPicker comes in M2). |
| 18 | Notifications | `notificationsPermission` | Asks to enable reading reminders (real prompt). |
| 19 | Paywall | `paywall` | Selectable subscription tiers (mock until M7 StoreKit). |

## Notes / ideas (not yet built)
- **Stat page** (optional): a problem-framing stat could replace/precede *How it works* (slot 7).
- **Attribution** (optional): a "Where did you hear about bookrot?" question could sit around slot 14.
