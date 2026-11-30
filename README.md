# LibPulse (Android, Flutter) — v0.1

Liberia's daily and trending stories, plus a Facebook post manager where **nothing is posted until you tap Approve**.

## What works in this version

| Area | What it does |
|---|---|
| Trending | Pulls stories from your sources (RSS feeds and Facebook Pages), tags topic and county, ranks by freshness, engagement and how many sources cover the same story. Today / Rising / Saved tabs. |
| Offline & data saver | Last feed is cached on the phone; save stories for offline; data saver stops photos loading until tapped. |
| Discover | Search, topic chips, filter by any of the 15 counties. |
| Facebook account | Facebook Login, lists the Pages you manage and whether your role can post. |
| Posts & approval | Write a post or "Prepare a Facebook post" from any story → it goes to **Awaiting approval**. Approve → confirm dialog → published to your Page now, or scheduled (10 min – 30 days ahead). Edit / Reject at any time. History tab. |
| Personal profile | Meta does not let any app post to a personal profile (publish_actions was removed in 2018) or to Groups (Groups API removed April 2024). On approval the app copies your text and opens the share sheet; pick Facebook, paste if needed, press Post. |

Not yet built (next phase, on Firebase): in-app chat and groups, video/photo story viewer.

## 1. Create the Android project around this code

You need Flutter installed (`flutter doctor` should pass).

```bash
cd libpulse
flutter create --platforms=android --org com.sahr --project-name libpulse .
```
`flutter create` keeps the files already here (lib/, test/, pubspec.yaml) and only adds the android/ folder.

## 2. Create your Meta (Facebook) app

1. Go to developers.facebook.com → My Apps → Create App → use case **"Manage everything on your Page"** (or "Other" → Business).
2. App settings → Basic: copy the **App ID**. Advanced → copy the **Client token**.
3. Add the **Facebook Login** product → Android platform:
   - Package name: `com.sahr.libpulse`
   - Class name: `com.sahr.libpulse.MainActivity`
   - Key hash: run
     `keytool -exportcert -alias androiddebugkey -keystore ~/.android/debug.keystore | openssl sha1 -binary | openssl base64`
     (password `android`) and paste the result.
4. Leave the app in **Development mode**. In Development mode, you (as the app's admin) can use
   `pages_show_list`, `pages_manage_posts` and `pages_read_engagement` on your own Pages **without App Review**.
   App Review is only needed if other people will use the app, or to read Pages you don't manage
   ("Page Public Content Access").

## 3. Add the Facebook settings to Android

```bash
dart run tool/setup_android.dart YOUR_APP_ID YOUR_CLIENT_TOKEN
flutter pub get
flutter test        # ranking tests
flutter run         # phone connected with USB debugging on
```

## 4. First run

1. **Account → Connect Facebook** → log in and tick the Pages you want LibPulse to manage.
2. **Account → Add source** → add RSS feeds of Liberian news sites (most WordPress news sites publish one at `https://SITE/feed`), and Facebook Pages by ID/username.
3. Pull down on **Trending** to refresh.
4. Open a story → **Prepare a Facebook post** → **Posts → Approve**.

## Good to know

- **Tokens:** login gives a short-lived token (about 1–2 hours). When posting says the session expired, tap Account → Refresh Pages (or Disconnect/Connect). Lasting tokens need a small server that swaps tokens with the App Secret — never put the App Secret in the app. That server is part of the Firebase phase.
- Tokens are stored with Android's encrypted storage (`flutter_secure_storage`), never in plain files.
- Facebook Pages you don't manage will show an error in Account › Sources until Meta approves Page Public Content Access; RSS sources work right away.
- Graph API version is set in `lib/config.dart` (`v27.0`).

## Code map

```
lib/
  main.dart, theme.dart, config.dart
  models/      story.dart, post_draft.dart
  services/    facebook_service.dart  (login, Pages, publish/schedule, read Page posts)
               feed_service.dart      (RSS parsing, topic/county tagging, trending score)
               local_store.dart       (offline cache, drafts, sources, settings)
  state/       app_state.dart         (approval workflow: queue → approve → send)
  screens/     trending, story, discover, posts (approvals), compose, account
tool/setup_android.dart               (adds Facebook Login config to android/)
test/widget_test.dart                 (ranking tests)
```
