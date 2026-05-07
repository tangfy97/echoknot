# Firebase Setup

Echoknot iOS uses Firebase Authentication and Cloud Firestore only for optional Premium backup.

## Required production setup

1. Enable Firebase Authentication with Sign in with Apple.
2. Create Cloud Firestore in production mode.
3. Publish the repository rules:

```sh
firebase deploy --only firestore:rules
```

The rules in `../../firestore.rules` restrict cloud state reads and writes to `request.auth.uid == userId`, allow only the document paths used by `FirestoreSyncService`, and cap the synced collections to the app-supported limits.
