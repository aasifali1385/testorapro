# Testora Pro

A Flutter app where players earn small rewards by reaching goals in games:
play for 5 minutes, clear levels, collect in-game currency, keep a daily
streak and so on.

There are two builds:

- **The real app** (the default). Games, plans, progress and the wallet are in
  Firebase (project `testorapro`), and everything that moves money is done by
  the server in `server/`, which runs on Vercel. See [Going live](#going-live).
- **The demo** (`--dart-define=DEMO=true`). Games, progress and the wallet are
  simulated and saved on the device. It writes nothing to the database.

Goal progress is not tracked yet: in the real app a goal can be started but
not completed, so no reward can be claimed until tracking is added (or you set
a player's progress yourself with `python server/admin.py progress ...`).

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
`server/api/mojpay.py` (default address
`https://testorapro.vercel.app/api/mojpay`, change it with
`--dart-define=API_URL=https://.../api`):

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
- Firestore rules (`firestore.rules`): anyone may read `plans` and `games`; a
  signed-in user may read their own `orders`, `memberships/{their ID}` and
  `users/{their ID}`; the only thing the app may write is "I started this
  goal".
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
flutter run                              # the real app
flutter run --dart-define=DEMO=true      # the demo
flutter test
flutter analyze
```

`AppConfig.isDemo` (in `lib/app/config/app_config.dart`) is read from the
`DEMO` build flag and is `false` by default.

## Going live

**What is where**

| Firestore                          | Written by                    | Holds                                              |
| ---------------------------------- | ----------------------------- | -------------------------------------------------- |
| `plans/{id}`, `games/{id}`         | you (console, `admin.py seed`) | what is on sale and on offer                       |
| `orders`, `payments`, `memberships` | `api/mojpay.py`               | plan payments and the plan each user bought        |
| `users/{id}`                       | `api/wallet.py`               | balance, invite code, check-in streak              |
| `users/{id}/transactions`          | `api/wallet.py`               | wallet history                                     |
| `users/{id}/goals`                 | the app (`started`), the server (the rest) | progress in each goal                 |
| `users/{id}/friends`, `referralCodes` | `api/wallet.py`            | invites                                            |
| `withdrawals/{id}`                 | `api/wallet.py`, `admin.py`   | payout requests: `pending`, `paid` or `rejected`   |

The app calls `POST /api/wallet` for check-in, claiming a goal, using an
invite code and asking for a withdrawal. The server checks every rule again
(goal order, one goal a day, the plan's rate and earning limit, the invite
window and monthly cap) and is the only one that changes a balance.

**1. Firebase** (once)

```sh
firebase deploy --only firestore:rules
python server/admin.py seed        # the 4 plans and the sample games
```

In the Firebase console, turn on Google sign-in and add the Vercel and web
addresses to the authorized domains. Edit games in `games/{id}`: `name`,
`publisher`, `genre`, `storeRating`, `sizeMb`, `color`, `featured`, `tag`
(`hot`, `newGame`, `highReward`), `storeUrl` (the game's Play Store link, such
as `https://play.google.com/store/apps/details?id=com.example.dragonkeep`),
`active`, `order`, and `goals` (a list; each has `id`, `kind`, `title`,
`description`, `reward`, `target`, `unit`).

Installing is not a saved goal. "Install from Play Store" tries to open the
game named in its `storeUrl`: if it opens, the app notes on the phone that the
game is installed and the first goal unlocks; if not, it opens the store page.
The website can't see the phone's apps, so there the button opens the store
page and counts the game as installed without checking.
Without a `storeUrl`, the button searches the Play Store for the game's name,
and the Android app can't tell that it was installed, so its goals stay locked.
Fill it in for every real game.
The server and the database know nothing about installs.

**2. Vercel** (a new project whose root directory is `server`)

```sh
cd server
vercel            # first time: makes the project
vercel --prod
```

Environment variables (Project Settings → Environment Variables):

| Name                       | Value                                                     |
| -------------------------- | --------------------------------------------------------- |
| `FIREBASE_SERVICE_ACCOUNT` | the whole content of the `*firebase-adminsdk*.json` file  |
| `GMAIL_ADDRESS`            | the mailbox that gets Paytm's payment mails               |
| `GMAIL_APP_PASSWORD`       | an app password for that mailbox                          |
| `SWEEP_KEY`                | any long random text, for `GET /api/mojpay?sweep=1`       |

Then build the app with the address Vercel gave the project, if it is not
`https://testorapro.vercel.app`:

```sh
flutter build apk --release --dart-define=API_URL=https://<project>.vercel.app/api
```

**3. Paying withdrawals**

```sh
python server/admin.py withdrawals        # who is waiting, and how much
python server/admin.py paid <id>          # after you sent the money by UPI
python server/admin.py reject <id> why    # puts the money back in the wallet
```

**Tests for the server** run against the Firestore emulator, never the real
database:

```sh
firebase emulators:exec --only firestore --project demo-testora "python server/test_wallet.py"
```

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
- The server enforces unique codes, one code per account, no self-referral,
  the 7-day window and the monthly cap, and pays both bonuses when the friend
  claims their first goal. Still to do: hold rewards for a while before they
  can be withdrawn, and check for duplicate accounts (same device or UPI ID).

## Architecture

The app follows the **GetX pattern with a repository layer**:

```
lib/app/
  config/         build flags
  core/           theme, translations (en, hi), utils, shared widgets, mixins
  data/
    models/       GameOffer, Plan, Referrals, PlayerProgress, WalletTransaction
    demo/         sample game catalogue and plans
    repositories/ TaskRepository interface, ServerTaskRepository (the real
                  app) and DemoTaskRepository
    services/     AuthService, SettingsService (get_storage), FirestoreData,
                  WalletApi and PaymentApi (the server), PlanSync
  middlewares/    auth, guest and "game exists" route guards
  modules/<feature>/{bindings,controllers,views}
  routes/         named routes and pages
```

- **Views** are `GetView`s that only render and forward taps; state is read
  with `Obx`.
- **Controllers** hold screen state. Screens that show progress mix in
  `WatchesProgress`, which mirrors `TaskRepository.changes` into an
  `Rx<PlayerProgress>`.
- **`TaskRepository`** is plain Dart with no GetX types. `main.dart` registers
  `ServerTaskRepository` (Firestore and the wallet server) or, in the demo,
  `DemoTaskRepository`. Controllers and views are the same for both.
- **`PlayerProgress`** is immutable and holds the rules: goal status, plan
  rates and limits, wallet balance and the check-in streak. It is covered by unit tests in
  `test/demo_test.dart`.

## Translations

UI strings live in `lib/app/core/translations/app_translations.dart`.
`test/translations_test.dart` fails if a key used in `lib/` is missing, or
if the English and Hindi keys or placeholders differ. The Hindi text should
be checked by a native speaker before release.
