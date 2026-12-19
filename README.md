# Testora Pro

A **demo** Flutter app where players earn small rewards by reaching goals in
games: play for 5 minutes, clear levels, collect in-game currency, keep a
daily streak and so on.

The demo has no backend. Games, progress and the wallet are simulated and
saved on the device, so the whole flow can be tried without a server.

## Features

- **Onboarding**: three animated intro pages, shown once.
- **Sign-in**: Google sign-in through Firebase Auth, or a guest mode
  (demo builds only).
- **Home**:
  - Wallet card with a counting balance and a bar showing progress to the
    ₹30 withdrawal minimum.
  - Daily check-in with a 7-day streak.
  - Featured games carousel and genre filter.
  - Game sections: playing, new and finished.
- **Game page**: Install, then for each goal Start → Check progress → Claim.
  Claiming plays a confetti celebration.
- **One goal a day**: goals in a game unlock one at a time, in order. After
  a goal is claimed, the next one opens the next day (at local midnight),
  with a countdown on the game page and "Next goal unlocks tomorrow" on
  Home. Each game has its own daily goal, and installing doesn't count.
- **Monthly plans** for paid testers. A plan raises task rewards and caps what
  tasks can pay in its month at 2x its price:

  | Plan     | Price                                  | Task rewards | Earn up to |
  | -------- | -------------------------------------- | ------------ | ---------- |
  | No plan  | –                                      | 1x           | ₹50        |
  | Starter  | ₹25 until 31 Dec 2026 (50% off ₹49)    | 1.5x         | ₹98        |
  | Silver   | ₹99/month                              | 2x           | ₹198       |
  | Gold     | ₹199/month                             | 4x           | ₹398       |
  | Platinum | ₹499/month                             | 8x           | ₹998       |

  Plans never renew by themselves. Moving up charges the full price and starts
  a new month and a new limit. Check-in bonuses don't count towards the limit.
  Prices and rates are in `lib/app/data/demo/demo_plans.dart`.
- **Refer & earn**: every player has a 6-character invite code and a link,
  `https://<site>/invite?ref=CODE`, shared by WhatsApp or copied. When an
  invited friend claims their first goal, the friend gets ₹5 and the inviter
  gets ₹10 (up to 10 rewarded friends a month). One level only, and never
  tied to buying a plan. A code can be added in the first 7 days after
  sign-up. Rules are in `lib/app/data/models/referral.dart`.
- **Wallet**: transactions grouped by day, and a UPI withdrawal sheet that
  checks the UPI ID format.
- **Profile**: stats, English / हिन्दी, reset the demo, replay the intro,
  sign out.

### Before charging for plans

Buying a plan opens a payment page that shows only a QR code. The server is
`server/mojpay.py` (default address
`https://bnx-trading-py.vercel.app/api/mojpay`, change it with
`--dart-define=PAYMENT_API=...`):

- The app POSTs `{"amount": 25, "productId": "starter"}` with the
  player's Firebase ID token and draws the `upi` link from the reply as a QR
  code. The QR code is valid for 3 minutes.
- It listens to the order in Firestore (`orders/{orderId}`): `paid` starts the
  plan and `expired` offers a new QR code. It also asks `?orderId=` every 10
  seconds, because that call is what makes the server check for payments.
  Firestore rules must let a signed-in user read their own orders.
- Going back asks "Cancel transaction" or "Wait". Cancel POSTs
  `{"cancelOrderId": "ORD..."}`. Coming back to the app checks at once.
- Plans are in Firestore. `plans/{planId}` holds name, `price`,
  `rewardPercent`, `color`, `offerPercent`, `offerUntil` and `active`; the app
  loads them at start (the built-in plans are the fallback) and the server
  takes the price from there.
- Every amount is in whole rupees, in the app, the server and the database.
  A percentage that lands on half a rupee goes up (50% of ₹49 is ₹25).
- When a plan's order is paid, the server saves `memberships/{userId}` and the
  app takes the plan from there, so it survives a reinstall.
- Firestore rules: anyone may read `plans`; a signed-in user may read their
  own `orders` and `memberships/{their ID}`; nobody may write.
- The server must use a service account of the same Firebase project as the
  app (`testorapro`), or it refuses every sign-in with 401.
- Guests have no Firebase sign-in, so they must sign in with Google to pay.

Before a real launch:

- Get legal advice. Paying to join and earning up to 2x back can be treated as
  a money circulation or deposit scheme in India. Payouts should be funded by
  game publishers, never by other members' fees.
- Collect payments by UPI through a payment gateway, and start a plan only
  after the server has confirmed the payment. Never trust the app for this.
- Publish refund and cancellation terms, and a way to contact support.
- Keep the "earnings are not guaranteed" text next to every price.

### Fair play

Rewards are paid for playing only. Installing a game pays ₹0. Feedback goes
through an in-game survey, never as a paid Play Store rating or review.
Testora Pro itself isn't on the Play Store, but the games are: paying for
installs, ratings or reviews can get a publisher's game filtered or removed.

## Running

```sh
flutter pub get
flutter run                 # demo build (the default)
flutter test
flutter analyze
```

`AppConfig.isDemo` (in `lib/app/config/app_config.dart`) is read from the
`DEMO` build flag and is `true` by default. A production build should pass
`--dart-define=DEMO=false`. Until a server repository exists, `main.dart`
throws `UnimplementedError` for that case.

## Distribution

Testora Pro is shared as an APK, not through the Play Store.

```sh
flutter build apk --release   # build/app/outputs/flutter-apk/app-release.apk
```

- **Signing**: builds use the key in `android/key.properties`. Back up the
  `.jks` file and its passwords: without them, existing users can't install
  an update over their current app.
- **Updates**: there is no store to deliver them. Raise `version` in
  `pubspec.yaml` for every release. The app doesn't check for updates yet.
- **Download page**: host the APK on your own HTTPS site. Users have to allow
  installs from their browser the first time.
- **Developer verification**: Google is starting to require that apps
  installed outside the Play Store come from a verified developer. It began in
  four countries in September 2026 (not India) and is planned to go global
  from 2027. See https://developer.android.com/developer-verification/guides.

### How an invite code reaches a new player

| The friend...                                 | The code arrives by                                                       |
| --------------------------------------------- | ------------------------------------------------------------------------- |
| opens the link in a browser (web sign-up)     | the web app reads `?ref=` from the address and shows it on sign-in        |
| downloads the APK from that page              | the link is copied on download; they paste it on the app's sign-in screen |
| already has the app and taps "Open in app"    | `testorapro://open/invite?ref=CODE` opens the app on `/invite`              |
| taps the https link with the app installed    | Android App Link to `/invite` (needs the setup below)                     |
| got the code by message                       | typing it on the sign-in screen or the Refer & earn page                  |

The code is kept on the device until sign-in, then sent to the repository
once. Android can't pass anything from a browser download into a newly
installed APK, so copy and paste is the fallback.

**To ship it:**
- Build with `--dart-define=WEB_URL=https://your-site` (and `APK_URL` if the
  APK isn't at `/testorapro.apk`), so links point at your site.
- Serve the web app with every path falling back to `index.html`, so
  `/invite?ref=...` loads the app.
- For https links to open the app, set `testoraWebHost=your-site` in
  `android/gradle.properties` and serve `/.well-known/assetlinks.json` with
  the SHA-256 fingerprint of the key in `android/key.properties`:

  ```json
  [{
    "relation": ["delegate_permission/common.handle_all_urls"],
    "target": {
      "namespace": "android_app",
      "package_name": "com.testorapro.app",
      "sha256_cert_fingerprints": ["AA:BB:..."]
    }
  }]
  ```
- Move the rules to the server: unique codes, one code per account, no
  self-referral, the 7-day window and the monthly cap. Pay rewards from the
  server only after the friend's goal is verified, and hold them before they
  can be withdrawn. Check for duplicate accounts (same device or UPI ID).

## Architecture

The app follows the **GetX pattern with a repository layer**:

```
lib/app/
  config/         build flags
  core/           theme, translations (en, hi), utils, shared widgets, mixins
  data/
    models/       GameOffer, Plan, Referrals, PlayerProgress, WalletTransaction
    demo/         sample game catalogue and plans
    repositories/ TaskRepository interface + DemoTaskRepository
    services/     AuthService, SettingsService (get_storage)
  middlewares/    auth, guest and "game exists" route guards
  modules/<feature>/{bindings,controllers,views}
  routes/         named routes and pages
```

- **Views** are `GetView`s that only render and forward taps; state is read
  with `Obx`.
- **Controllers** hold screen state. Screens that show progress mix in
  `WatchesProgress`, which mirrors `TaskRepository.changes` into an
  `Rx<PlayerProgress>`.
- **`TaskRepository`** is plain Dart with no GetX types. To go live, add a
  server-backed implementation and register it in `main.dart` instead of the
  demo one. Controllers and views stay the same.
- **`PlayerProgress`** is immutable and holds the rules: goal status, plan
  rates and limits, wallet balance and the check-in streak. It is covered by unit tests in
  `test/demo_test.dart`.

## Translations

UI strings live in `lib/app/core/translations/app_translations.dart`.
`test/translations_test.dart` fails if a key used in `lib/` is missing, or
if the English and Hindi keys or placeholders differ. The Hindi text should
be checked by a native speaker before release.
