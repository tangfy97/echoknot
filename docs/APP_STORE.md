# App Store

Everything App Store Connect needs for Echoknot 2.0. Replaces the 1.x review notes, submission
template and beta checklist.

## Build

- Bundle ID `com.tangspark.echoknot.ios`, team `X933P26489`, App Store ID 6759283356
- Version 2.0 (18), set in `ios/Echoknot/project.yml`
- Privacy policy: https://tang-spark.no/echoknot-support.html#privacy (merge the
  `echoknot/privacy-2.0` branch of tang-spark.no when 2.0 is released)
- Support: https://tang-spark.no/echoknot-support.html

## Subscription

Group `22075200` ("Echoknot Premium"), both plans at the same level of service:

| Product | Period | Introductory offer | Price (owner sets) |
|---|---|---|---|
| `com.tangspark.echoknot.premium.yearly` | 1 year | Free trial, 1 week, new subscribers | about 6× the monthly price |
| `com.tangspark.echoknot.premium.monthly` | 1 month | none | |

- The ids live in `Domain/PremiumAccess.swift` (`PremiumProducts`), in `Echoknot.storekit` (local
  testing, prices there are placeholders) and in tang-spark.no `netlify/echoknot/entitlement.mjs`.
  Change all three together.
- App Store Connect, once per product: display name and description (en, zh-Hans, zh-Hant), the
  review screenshot (the paywall), **Family Sharing on**. App → Subscriptions → **Billing Grace
  Period on** (16 days, all renewals).
- Free Premium for testers or press: Offer Codes on either product.
- The purchase screen is a StoreKit 2 paywall (Features/Premium/PaywallView.swift): a playable
  preview of a story read aloud, a Free vs Premium table, a trial timeline for trial-eligible
  accounts, and a bar with the two plans, the button, the full renewal terms (trial length, price,
  period, auto-renewal, how to cancel), Restore, offer code redemption, Terms of use and Privacy
  policy. Prices, trial and eligibility come from StoreKit, never from code.
- Local testing: Xcode's Run uses `Echoknot.storekit` (Debug → StoreKit → Manage Transactions to
  expire, refund or put a subscription in grace).

## App Privacy answers

Data linked to the user, used for App Functionality only, not used for tracking:

| Type | Why |
|---|---|
| Other User Content | Words sent for AI fills and stories; text read aloud in a natural voice; the library when Premium backup is on |
| User ID | The anonymous Firebase ID (daily AI limits) and the Apple account ID (backup) |
| Email Address | Only if the user signs in with Apple and shares it |
| Purchase History | The signed App Store transaction (and renewal info in grace), so the server applies Premium limits |

Not collected: contacts, location, health, financial info, browsing, search, identifiers for
advertising, usage data, diagnostics. `ios/Echoknot/PrivacyInfo.xcprivacy` declares the same four
types and the UserDefaults API reason (CA92.1).

## Notes for App Review

Paste into App Review Information → Notes:

> Echoknot is a vocabulary notebook. Everything works without an account or a subscription.
>
> AI: on first launch the app asks whether to use AI (it explains that words are sent to our server
> and Alibaba Cloud's Qwen model). Choosing "Allow AI" lets the app fill in meanings and write short
> stories. The choice can be changed in Settings → AI. Nothing is sent without it.
>
> To try it: on Today, type a Dutch word such as "fiets" in the field at the top and press
> Return. The meaning and example appear a moment later. After three words, Echo → Write a story.
>
> Premium (auto-renewable, yearly with a one-week free trial, or monthly) reads words and stories
> aloud in natural voices (Settings → Voice picks the voice; listening in the iPhone's own voice is
> free: Echo → a story → Listen), raises the daily AI limits (full word entries: knot page →
> "Add grammar and more"), adds backup with Sign in with Apple and exports words for Anki
> (Settings → Your data → Export for Anki). Settings → Echoknot Premium
> opens the subscription. Hearing a single word (the speaker by it) is free.
>
> Account deletion: Settings → Backup → Delete account (visible once signed in with Apple). It
> deletes the cloud backup and the account and revokes Sign in with Apple.

No demo account is needed.

## Screenshots

`docs/appstore/6.3/` (1206×2622, the iPhone slot) and `docs/appstore/ipad/` (2064×2752, the
13" iPad slot): Today, a word page, Wordbook and Echo, each under one headline, English only.

1. Quit Echoknot in the simulator, then fill it with example words:
   `python3 scripts/storeshot-seed.py "$(xcrun simctl get_app_container <device>
   com.tangspark.echoknot.ios data)/Library/Application Support/echoknot/library.sqlite"`.
   It replaces the simulator's library, so back it up first.
2. `xcrun simctl status_bar <device> override --time 9:41 --batteryLevel 100 …`, light mode.
3. Capture each screen with `xcrun simctl io <device> screenshot`, on an iPhone 18 Pro and an
   iPad Pro 11-inch.
4. `swift scripts/storeshot.swift <capture> <out> "<headline>" 1206 2622` (iPad: `2064 2752`).

## Release checklist

1. `scripts/check.sh` passes (iOS tests, server tests).
2. Release build for a device: `xcodebuild -project ios/Echoknot/EchoknotIOS.xcodeproj -scheme
   EchoknotIOS -configuration Release -destination generic/platform=iOS build`.
3. Firebase console → App Check: App Attest registered (done); register a debug token for
   development builds before switching the server to enforce.
4. Archive and upload from Xcode; fill App Privacy and Review Notes as above.
5. After approval: merge tang-spark.no `echoknot/privacy-2.0`.
6. When most users run 2.0 (Netlify function logs show few `appcheck_rejected`): set
   `ECHOKNOT_APPCHECK_MODE=enforce` on Netlify. Later, remove `/echoknot/api/ai/chat` (1.x only).
