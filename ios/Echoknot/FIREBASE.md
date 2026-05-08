# Firebase Setup

Echoknot iOS uses Firebase Authentication and Cloud Firestore only for optional Premium backup.

The default/free app path does not require a Firebase account and does not use Firestore. A user reaches Firebase only after all of these are true:

1. The App Store Premium entitlement is active.
2. The user chooses the cloud backup/sync path in Settings.
3. The user completes Sign in with Apple.

## Required production setup

1. Enable Firebase Authentication with Sign in with Apple.
2. Create Cloud Firestore in production mode.
3. Publish the repository rules:

```sh
firebase deploy --only firestore:rules
```

The rules in `../../firestore.rules` restrict cloud state reads and writes to `request.auth.uid == userId`, allow only the document paths used by `FirestoreSyncService`, and cap the synced collections to the app-supported limits.

## App configuration

Firebase secrets are not stored in `LocalSecrets.xcconfig`. The iOS target uses the bundled `GoogleService-Info.plist` for Firebase project configuration, which is expected for Firebase iOS apps. Cloud data protection depends on Firebase Authentication plus the published Firestore security rules above.

Premium subscription setup stays in Xcode build configuration:

```xcconfig
PREMIUM_SUBSCRIPTION_PRODUCT_ID = com.tangspark.echoknot.premium.monthly
```

Temporary free Premium access should be issued through App Store subscription Offer Codes for the same product, not through client-side invite codes.
