# Connecting a game to Testora Pro

For the developers of the games. Testora Pro opens the game with a **play
code**, and the game sends that code back with the player's progress. Without
this, the game can't be opened from Testora Pro and its goals can't be reached.

- A code belongs to one player and one game, and works until midnight in India.
- The player gets a new code each day, by opening the game from Testora Pro.
- Send nothing about the player: the code is enough.

You need two things from Testora Pro: the **goal IDs** of your game, and what
each goal counts.

## 1. Accept the link

In `AndroidManifest.xml`, inside the game's main activity. Also set
`android:launchMode="singleTask"` on that activity, so that a game that is
already open gets the code too.

```xml
<intent-filter>
    <action android:name="android.intent.action.VIEW"/>
    <category android:name="android.intent.category.DEFAULT"/>
    <category android:name="android.intent.category.BROWSABLE"/>
    <data android:scheme="testoraplay" android:host="play"/>
</intent-filter>
<!-- Flutter games: the link is a code, not a screen to open. -->
<meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>
```

The link is `testoraplay://play?code=ABCDEFGH23456789`. The game also needs the
`INTERNET` permission in `android/app/src/main/AndroidManifest.xml`.

## 2. Report progress

**Flutter:** copy [testora_play.dart](testora_play.dart) into `lib/` and add the
packages it needs:

```sh
flutter pub add http package_info_plus shared_preferences app_links
```

In `main()`, after `WidgetsFlutterBinding.ensureInitialized()`:

```dart
unawaited(TestoraPlay.instance.init(playTimeGoal: 'play')); // the ID of the play-time goal
AppLinks().uriLinkStream.listen((link) {
  final code = link.queryParameters['code'];
  if (link.scheme == 'testoraplay' && code != null) {
    TestoraPlay.instance.opened(code);
  }
});
```

A game that reads the link in its own way doesn't need `app_links`; it only has
to call `opened(code)`.

Then, wherever the player gets further:

```dart
TestoraPlay.instance.add('levels');       // cleared a level
TestoraPlay.instance.add('diamonds', 20); // earned 20 diamonds
```

Play time, saving, sending and codes that ran out are taken care of.

**Anything else (Unity, Godot, ...):** read the code from the link that opened
the game (in Unity: `Application.absoluteURL` and `Application.deepLinkActivated`)
and send this when the game opens, about once a minute, and when it is closed:

```
POST https://testora-mu.vercel.app/api/play
Content-Type: application/json

{"code": "ABCDEFGH23456789", "installedAt": 1766650000000, "goals": {"play": 4, "levels": 2}}
```

| Field         | What it is                                                                  |
| ------------- | --------------------------------------------------------------------------- |
| `code`        | The code from the link. Keep it, and use it until a new one comes.          |
| `installedAt` | Android's `PackageInfo.firstInstallTime`, in milliseconds.                  |
| `goals`       | By goal ID, how much was done **since this code came**. Always the total, not only what is new, so a lost report does no harm. |

## What to send for each kind of goal

| Goal                                   | Send                                                        |
| -------------------------------------- | ----------------------------------------------------------- |
| Play for 5 minutes today               | Whole minutes in the foreground                             |
| Clear 3 levels, earn 500 diamonds      | Levels cleared or diamonds earned with this code. Testora Pro adds the days together. |
| Play 3 days in a row                   | `1` once it is done for today                               |
| Score 50 runs in one match, finish the tutorial | Nothing at first, and the goal's whole target once it is reached |

When a new code comes, start counting from zero again.

## The answers

| Status | Meaning                                                                          |
| ------ | -------------------------------------------------------------------------------- |
| 200    | Saved. `goal` is the goal that is open today, with `value`, `target` and `done`; `null` when the player is finished for today. Only the open goal counts. |
| 400    | Something is wrong in the request; `message` says what.                          |
| 404    | The game is no longer on offer.                                                  |
| 410    | The code is for another day. Forget it, and stop sending until a new one comes.  |
| 5xx    | Try again with the next report.                                                  |
