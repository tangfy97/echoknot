# App Store Connect Submission Template (Echoknot iOS)

Last updated: May 8, 2026

## Build metadata
- Platform: iOS
- Bundle ID: `com.tangspark.echoknot.ios`
- Version (`CFBundleShortVersionString`): `1.3`
- Build (`CFBundleVersion`): `17`

## Required URLs
- Privacy Policy URL: `https://tang-spark.no/echoknot-support.html#privacy`
- Support URL: `https://tang-spark.no/echoknot-support.html`
- Marketing URL (optional): `https://tang-spark.no/echoknot.html`

## App Review Information
- Contact first name: `<fill>`
- Contact last name: `<fill>`
- Contact phone: `<fill>`
- Contact email: `<fill>`
- Demo account required: `No`
- Notes for reviewer: copy from `APP_REVIEW_NOTES.md`

## Age rating / content
- Confirm language-learning content scope.
- Confirm there is no public user-generated sharing feed.
- Confirm Premium unlocks optional backup/sync plus higher daily AI quota and does not gate core learning flows.

## In-App Purchases / subscriptions
- Add the auto-renewable subscription product for Echoknot Premium.
- Subscription group ID: `22075200`
- Product ID: `com.tangspark.echoknot.premium.monthly`
- Reference name suggestion: `Echoknot Premium Monthly`
- Duration: `1 Month`
- Confirm the product ID matches `PREMIUM_SUBSCRIPTION_PRODUCT_ID` in the app build config.
- If using voucher-style access, create App Store subscription Offer Codes for the same Premium product.

## App Privacy questionnaire
Use `PRIVACY_POLICY.md` as source and align disclosures with actual behavior:
- Local storage of user-created knots, saved echoes, and settings
- Optional Sign in with Apple for Premium users who choose cloud backup
- Optional cloud backup of user data to Firebase/Firestore after Premium entitlement and account sign-in
- Optional network transfer to the Echoknot AI proxy for user-triggered AI actions; the backend uses Alibaba Cloud DashScope/Qwen
- No login required for free/local-only usage
- No public profile, social graph, or shared feed

## Account and entitlement notes
- The app is fully usable without creating an account.
- Account sign-in is optional and only shown after a valid Premium entitlement is active.
- Premium may be activated through normal subscription purchase or through an App Store subscription Offer Code.

## Screenshots checklist
- iPhone screenshots (required)
- iPad screenshots (required if iPad supported)
- Optional app preview videos
- Include at least one Settings screenshot that shows local-first messaging, Premium AI quota, and optional backup positioning

## Distribution plan
- TestFlight internal testing: `<date>`
- TestFlight external testing (optional): `<date>`
- App Store submission target (optional): `<date>`
