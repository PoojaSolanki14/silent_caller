# Silent Caller

Android app: calls from a chosen set of contacts arrive **without any sound**.
The call still reaches the screen and still lands in the call log — it just
doesn't make noise. Nobody is blocked unless you ask for it.

Android only. iOS gives apps no access to incoming calls or the ringer, so the
iOS build is a placeholder.

## How it silences a call

Two mechanisms, picked automatically:

| Mode | When | Behaviour |
|---|---|---|
| **Call screening** (primary) | Android 10+ and you grant the call screening role | The system asks us about the call *before it rings*. We answer `setSilenceCall(true)`. Zero ringtone escapes, and calls can be declined outright. |
| **Ringer mute** (fallback) | Android 7–9, or the screening role was declined | A `PHONE_STATE` receiver reads the incoming number and drops the ringer. A short burst of ringtone can slip through, and "Decline" degrades to silencing. |

The fallback stands down whenever screening is active, so the two never fight
over the ringer.

## Features

**Per-contact action.** Each contact is Silent, Vibrate, or Decline. Decline
needs the screening role — the UI disables it otherwise instead of pretending.

**Repeat-caller escape hatch.** If the same number calls again within a window
you choose (1–15 min, default 3), the second call rings normally. This is how
iOS and Android's own Do Not Disturb behave, and it's what makes silencing a
family member sane.

**Active hours.** Restrict silencing to a time window and a set of weekdays.
Overnight windows (22:00 → 07:00) are handled; outside the window everyone
rings.

**Silence unknown callers.** One switch silences any number not in your address
book. If contacts permission is missing the lookup answers "known", so a
missing permission can never silence everybody.

**Notification afterwards.** A low-importance notification (it must not make a
sound itself) telling you what was silenced and why.

**Auto-reply SMS.** Optional text back to the caller. Only fires for contacts
actually on your list — auto-replying to silenced unknown numbers would be
answering spam with your number.

**Quick settings tile.** Pause and resume from the notification shade.

**Backup / restore.** Export rules and settings as JSON through the system file
picker, restore the same way. No third-party file plugins — it goes through
`ACTION_CREATE_DOCUMENT` / `ACTION_OPEN_DOCUMENT` on the existing channel.

## Permissions

| Permission | Needed for | Asked how |
|---|---|---|
| Call screening role | Primary mode, and declining calls | System dialog, from the status card |
| `READ_CONTACTS` | Contact picker, and the unknown-caller lookup | Runtime prompt |
| `READ_PHONE_STATE` + `READ_CALL_LOG` | Fallback mode — the number is hidden without the call log permission on Android 9+ | Runtime prompt |
| `ACCESS_NOTIFICATION_POLICY` | Fallback mode — changing ringer mode needs Do Not Disturb access | Opens the system DND screen |
| `VIBRATE` | Vibrate rules | Granted at install |
| `POST_NOTIFICATIONS` | The after-the-fact notification | Runtime prompt, when you switch it on |
| `SEND_SMS` | Auto-reply | Runtime prompt, when you switch it on |

If the screening role is granted, none of the fallback permissions are needed;
the status card hides those buttons.

## Layout

```
lib/
  main.dart                  app shell, Material 3 theme seeded from the wallpaper
  src/
    models.dart              SilentRule, SilenceAction, Schedule, AppSettings, NativeStatus
    native_bridge.dart       MethodChannel wrapper
    app_state.dart           shared ChangeNotifier every screen listens to
    home_page.dart           status card, master switch, quick toggles, rule list
    settings_page.dart       schedule, repeat window, notifications, auto-reply, backup
    history_page.dart        calls that were actually silenced
    pick_contact_page.dart   searchable contact picker
    widgets.dart             shared bits: section headers, avatars, chips, formatting

android/app/src/main/kotlin/com/example/silent_caller/
  MainActivity.kt                 MethodChannel, role/permission requests, backup pickers
  Decision.kt                     the one place that decides what happens to a call
  Aftermath.kt                    what follows a decision: log, buzz, notify, text back
  SilentCallScreeningService.kt   primary path
  PhoneStateReceiver.kt           fallback path
  RingerGuard.kt                  mute + restore the ringer, survives process death
  SilentTileService.kt            quick settings tile
  Store.kt                        rules, settings, repeat memory, activity log
  Roles.kt                        shared role/permission checks
```

### Three things that make it actually work

**Rules and settings live in native `SharedPreferences`, not in Dart.** The
screening service, the receiver and the tile are all started by the system when
the Flutter engine is dead, so Dart can never be the source of truth. Dart
writes through the MethodChannel; `Store` is the only copy that matters.

**One decision engine, two callers.** `Decision.evaluate()` is the single place
that weighs the master switch, the schedule, the repeat window, the rules and
the unknown-caller setting. The screening service and the fallback receiver both
route through it, so the two paths cannot drift apart.

**Numbers are matched on digits, with a suffix comparison.** An incoming call
shows up as `+919876543210`, the contact stores `098765 43210`. Both are
stripped to digits and matched if one ends with the other, requiring at least 7
shared digits. Withheld and private numbers never match — they ring normally.

## Icons

`tool/make_icons.py` draws the bell-with-slash
mark with PIL and writes every density: adaptive foreground + monochrome
(themed icons), legacy square and round launcher PNGs, and the white
status-bar / quick-settings glyph. The adaptive background is a gradient vector
in `res/drawable/ic_launcher_background.xml`.

## Running it

```
flutter run
```

`android/gradle.properties` sets `kotlin.incremental=false`. The pub cache is on
`C:` while this project is on `D:`, and Kotlin's relocatable incremental caches
cannot compute a relative path across drive roots — without the flag the build
fails with *"this and base files have different roots"*. Remove it if the
project ever moves onto the same drive as the pub cache.

On Xiaomi/MIUI devices `flutter install` can fail with
`INSTALL_FAILED_USER_RESTRICTED`. `adb install -r -t <apk>` goes through, or
enable "Install via USB" in developer options.

**Dependency note:** `dynamic_color` is deliberately *not* used. Version 2.x
targets a different Material library and won't type-check against Flutter's
`ColorScheme`; version 1.8.1 pins `compileSdk 31` and fails AAR metadata checks.
The wallpaper accent is read directly from `android.R.color.system_accent1_500`
over the existing channel instead, and `ColorScheme.fromSeed` does the rest.

## Testing on a device

1. Install, open, tap **Set as call screening app**, accept the system dialog.
2. The status card should turn to *Active — call screening*.
3. Tap **Add contact**, pick someone, and set their action with the chip.
4. Call the phone from that number. The screen lights up, nothing sounds.
5. Open the history screen — the call is listed as `no ring`.

To exercise the fallback instead, decline the screening role and grant phone +
DND access; the card switches to *Active — fallback mode*.

Watch decisions land in real time:

```
adb logcat -s SilentCaller
```

Each incoming call logs its outcome and the reason, e.g.
`SILENCE for +919876543210 - on the silenced list`.

## Security

**The `PHONE_STATE` receiver is authenticated against reality.** A receiver for
a system broadcast must be exported, so any app on the device can send it a
forged `PHONE_STATE` naming any number. Unchecked, that is a way to mute
somebody's ringer on demand: fake a RINGING, never send the IDLE. So the
receiver asks `TelephonyManager` whether the line is actually ringing before it
touches anything - a forged intent cannot change that answer. Belt and braces,
`RingerGuard` arms a two-minute alarm whenever it mutes, so a muted ringer can
never outlive the call that caused it even if the process is killed.

**No readable record of who called you.** Repeat-caller detection and the
auto-reply cooldown only need to answer "have I seen this number before?", so
they are keyed by a SHA-256 hash salted with a per-install random value. The app
holds no plaintext log of numbers it merely observed - only of the ones it acted
on, which is the history you asked to see. The salt never leaves the device and
is excluded from export.

**Nothing is backed up off the phone.** `allowBackup="false"` plus explicit
`dataExtractionRules` and `backup_rules.xml` keep the silenced list out of
Google's cloud backup and out of device-to-device transfer. Use the in-app
Export if you want a copy, so the choice is yours and you pick where it lands.

**Auto-reply is rate limited.** Every reply is a billable SMS, so it is one per
caller per 30 minutes. A run of calls cannot become a run of charges.

**Release builds are properly signed and not debuggable.** A debug build is
`debuggable`, which means any local process can attach to it, and the Dart VM
service listens on localhost. For an app holding the call screening role that is
the wrong build to leave installed - use `flutter build apk --release`. Signing
comes from `android/key.properties`, which is gitignored along with the
keystore.

**No network code at all.** Nothing leaves the phone except the SMS you
explicitly configure.

The screening service and the tile are guarded by `BIND_SCREENING_SERVICE` and
`BIND_QUICK_SETTINGS_TILE`, so only the OS can bind them. Prefs are
`MODE_PRIVATE`. Backup import is parse-only with exceptions caught; the worst a
malicious file can do is give you a junk rule list.

Two things are inherent to the job and cannot be designed away: holding the
screening role means the app sees every incoming number, and an exported backup
is plaintext names and numbers wherever you choose to save it.

### Keystore

`android/upload-keystore.p12` and `android/key.properties` are generated and
gitignored. **Back them up offline.** If you publish with this key and then lose
it, you can never ship an update to that listing - Google cannot reset it for
you.

Without `key.properties` present (a fresh clone, CI) release builds fall back to
the debug key rather than failing, so check what you actually signed before
shipping:

```
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
```

It should say `CN=Silent Caller`, not `CN=Android Debug`.

## Before publishing

`CallScreeningService`, `READ_CALL_LOG` and `SEND_SMS` all fall under Play
Store's restricted permissions policy. Publishing needs a permissions
declaration justifying each one; "silence calls from selected contacts" is an
accepted use case for the first two, but SMS auto-reply is the hardest to get
approved and is the obvious thing to cut from a Play build. None of this applies
to sideloading for personal use.

Also worth doing before a release build: change `applicationId` off
`com.example.silent_caller` and add a real signing config in
`android/app/build.gradle.kts`.
