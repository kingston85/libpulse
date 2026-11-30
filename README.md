# LibPulse (Android, Flutter) — v0.2

Liberia's daily and trending stories, group chats, 24-hour photo/video stories,
and a Facebook post manager where **nothing is posted until you tap Approve**.

## Features

| Area | What it does |
|---|---|
| Trending | Stories from your sources (RSS feeds + Facebook Pages), tagged by topic and county, ranked by freshness, engagement and how many sources cover them. Today / Rising / Saved. |
| Stories | 24-hour photos and videos (≤30 s, ≤15 MB) in a row at the top of Trending. Expired ones are deleted every hour. |
| Chats & groups | Public or private groups by topic/county, real-time messages, photos, "is typing…", share a trending story into a group. Works offline: messages queue and send when you're back online. |
| Low data | Data saver (photos/videos load only when tapped), offline feed cache, saved stories, compressed uploads, 50 MB chat cache. |
| Facebook posts | Write a post or "Prepare a Facebook post" from a story → **Awaiting approval** → Approve → published to your Page now or at a scheduled time. |
| Personal profile / Groups on Facebook | Meta lets no app post there. On approval the app copies the text and opens the share sheet; you press Post in Facebook. |
| Stays signed in | A Cloud Function swaps the short Facebook login for a long-lived token (~60 days); Page tokens made from it don't expire. The App Secret never touches the phone. |

## Setup

### 1. Tools
- Flutter (stable), Android Studio or a phone with USB debugging
- Node.js 22 and the Firebase CLI: `npm install -g firebase-tools`
- FlutterFire CLI: `dart pub global activate flutterfire_cli`

### 2. Create the Android project around this code
```bash
git clone https://github.com/kingston85/libpulse && cd libpulse
flutter create --platforms=android --org com.sahr --project-name libpulse .
```

### 3. Meta (Facebook) app
1. developers.facebook.com → Create App → use case **"Manage everything on your Page"**.
2. Copy the **App ID**, **App Secret** (Basic) and **Client token** (Advanced).
3. Add **Facebook Login** → Android: package `com.sahr.libpulse`, class `com.sahr.libpulse.MainActivity`, and your key hash:
   `keytool -exportcert -alias androiddebugkey -keystore ~/.android/debug.keystore | openssl sha1 -binary | openssl base64` (password `android`).
4. Keep it in **Development mode**: as the app's admin you can post to your own Pages without App Review.
5. Add the settings to Android:
   ```bash
   dart run tool/setup_android.dart YOUR_APP_ID YOUR_CLIENT_TOKEN
   ```

### 4. Firebase project
1. console.firebase.google.com → Add project → `libpulse`.
2. Switch it to the **Blaze** (pay-as-you-go) plan — Cloud Storage and Cloud Functions require it.
   Usage at this scale normally stays inside the free allowance; set a budget alert of a few dollars in Google Cloud Billing.
3. **Authentication** → Sign-in method → enable **Facebook** (paste App ID + App Secret) and **Email/Password**.
   Copy the OAuth redirect URI it shows into Meta → Facebook Login → Settings → Valid OAuth Redirect URIs.
4. Create **Firestore** (Native mode, region `europe-west1`) and **Storage**.
5. Connect the app and deploy:
   ```bash
   firebase login
   flutterfire configure --project=YOUR_FIREBASE_PROJECT_ID --platforms=android   # writes lib/firebase_options.dart
   firebase use YOUR_FIREBASE_PROJECT_ID
   firebase functions:secrets:set FB_APP_SECRET        # paste the Meta App Secret
   cd functions && npm install && cd ..
   firebase deploy --only firestore,storage,functions  # asks for FB_APP_ID the first time
   ```

### 5. Run
```bash
flutter pub get
flutter test
flutter run
```
Then: **Account → Connect Facebook** (tick your Pages) → **Account → Add source** (news RSS feeds such as `https://SITE/feed`, or Facebook Page IDs) → pull to refresh **Trending**.

## Code map
```
lib/
  main.dart                 Firebase init, offline cache
  config.dart, theme.dart
  models/                   story, post_draft, social (groups, messages, 24-h stories)
  services/
    facebook_service.dart   login, Pages, publish/schedule (only after approval)
    feed_service.dart       RSS parsing, topic/county tags, trending score
    social_service.dart     Firebase auth, groups, messages, typing, stories, token exchange
    local_store.dart        offline feed, drafts, sources, settings
  state/app_state.dart      approval workflow and app state
  screens/                  trending, story, discover, chats, group chat, story viewer,
                            post story, posts (approvals), compose, account
  widgets/                  story card, stories row, sign-in, share-to-group
functions/index.js          exchangeFacebookToken, cleanupExpiredStories
firestore.rules, storage.rules, firestore.indexes.json
tool/setup_android.dart     adds Facebook Login config to android/
```

## Security notes
- Facebook tokens are kept in Android encrypted storage (`flutter_secure_storage`).
- The Cloud Function checks the token belongs to this Meta app and to the signed-in person before exchanging it.
- Firestore rules: only members read or write a group's messages; people can only add or remove themselves; stories and messages can only be posted as yourself.
