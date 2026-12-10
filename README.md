<div align="center">

<img src="screenshots/app_icon.webp" width="110" alt="Silent Caller icon" />

# Silent Caller

**Calls from the people you choose arrive without a sound.**

The call still shows on screen and still lands in your call log — it just doesn't ring. Nobody is blocked unless you ask for it.

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Kotlin](https://img.shields.io/badge/Native-Kotlin-7F52FF?logo=kotlin&logoColor=white)
![Material 3](https://img.shields.io/badge/Material%203-Dynamic%20colour-6750A4)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)
![No internet](https://img.shields.io/badge/Network-none-success)
![Version](https://img.shields.io/badge/version-1.0.0-blue)
![License](https://img.shields.io/badge/license-All%20rights%20reserved-red)

### [⬇️ Download the APK](apk/SilentCaller-v1.0.0.apk)

</div>

---

## 📑 Contents

1. [Screenshots](#-screenshots)
2. [Features](#-features)
3. [Download & install the APK](#-download--install-the-apk)
4. [How to use the app](#-how-to-use-the-app)
5. [Permissions explained](#-permissions-explained)
6. [Privacy & security](#-privacy--security)
7. [Tech stack](#-tech-stack)
8. [Build it from source](#-build-it-from-source)
9. [Project structure](#-project-structure)
10. [FAQ & troubleshooting](#-faq--troubleshooting)

---

## 📸 Screenshots

| Home (paused) | Add a contact | Contact added | Active — call screening |
|:---:|:---:|:---:|:---:|
| <img src="screenshots/silent_caller_1.webp" width="200" /> | <img src="screenshots/silent_caller_2.webp" width="200" /> | <img src="screenshots/silent_caller_3.webp" width="200" /> | <img src="screenshots/silent_caller_4.webp" width="200" /> |
| **Unknown callers silenced** | **Settings** | **More settings** | |
| <img src="screenshots/silent_caller_5.webp" width="200" /> | <img src="screenshots/silent_caller_6.webp" width="200" /> | <img src="screenshots/silent_caller_7.webp" width="200" /> | |

---

## ✨ Features

| | Feature | What it does |
|---|---|---|
| 🔕 | **Silence chosen contacts** | Pick people from your contacts or type a number — their calls won't ring |
| 🎚️ | **Three actions per contact** | **Silent**, **Vibrate** only, or **Decline** the call |
| ❓ | **Silence unknown callers** | One switch silences every number that isn't in your contacts |
| 🔁 | **Repeat-caller escape** | If the same person calls again within 1–15 min (default 3), the call rings — for emergencies |
| 🕘 | **Active hours** | Only silence at certain times and on chosen weekdays (overnight like 22:00 → 07:00 works) |
| 🔔 | **Quiet notification** | A silent notification afterwards so you never miss a call entirely |
| 💬 | **Text them back** | Optional auto-reply SMS — only to contacts on your list, at most once per 30 minutes |
| 📜 | **History** | See every call that was silenced, with Undo when clearing |
| ⚡ | **Quick settings tile** | Pause and resume from the notification shade |
| 💾 | **Backup & restore** | Export your list and settings to a JSON file and restore it later |
| 🎨 | **Material You** | Colours follow your wallpaper |
| 🔒 | **Fully offline** | No internet permission at all — nothing leaves your phone |

---

## 📲 Download & install the APK

> **Requirements:** an Android phone running **Android 7.0 (Nougat) or newer**. **Android 10+** is recommended — it silences calls *before* they ring and supports **Decline**.

### Step 1 — Download

- Open this repository on your phone and tap **[`apk/SilentCaller-v1.0.0.apk`](apk/SilentCaller-v1.0.0.apk)**, then tap **Download** (the ⬇️ "Download raw file" button on the right).
- Or download it on a computer and send it to your phone (USB cable, Google Drive, WhatsApp to yourself, etc.).

### Step 2 — Allow installs from your browser / file manager

Android blocks apps that don't come from the Play Store until you allow it once:

1. Open the downloaded file (from your **notifications** or the **Downloads** folder).
2. If you see *"For your security, your phone is not allowed to install unknown apps from this source"*, tap **Settings**.
3. Turn on **Allow from this source**, then press **Back**.

> On Xiaomi / Redmi / POCO phones this is under **Settings → Privacy protection → Special permissions → Install unknown apps**.
> On Samsung phones: **Settings → Apps → ⋮ → Special access → Install unknown apps**.

### Step 3 — Install

1. Tap **Install**.
2. If **Google Play Protect** shows *"App scanned / unknown developer"*, tap **More details → Install anyway**. This appears for any app that isn't on the Play Store — especially apps that handle calls.
3. Tap **Open** — Silent Caller is ready. 🎉

---

## 🧭 How to use the app

### 1. Make it your call screening app (Android 10+)
On the status card, tap **Set as call screening app** and accept the system dialog.
The card turns blue and reads **Active — call screening**. Calls are now silenced *before* the phone rings.

> **Android 7–9, or if you said no:** tap **Allow phone access** and **Allow Do Not Disturb access** instead. The card reads **Active — fallback mode**. This mutes the ringer as the call arrives (a split-second of ringtone may slip through, and Decline works as Silent).

### 2. Add people to silence
1. Tap **+ Add contact**.
2. Choose **Choose from contacts** (search and tap a person) or **Enter a number** (type it and tap **Add**).
3. They appear under **Silenced contacts** — *"Calls from … will be silent."*

### 3. Choose what happens to their calls
Tap the chip next to a contact (it starts as **Silent**) and pick:
- 🔕 **Silent** — the call shows on screen with no sound
- 📳 **Vibrate** — no ringtone, just a buzz
- 📵 **Decline** — the call is rejected (needs call screening mode)

Tap **✕** to remove someone from the list.

### 4. Turn silencing on or off
Use the **Silencing** switch on the home screen — or add the **Silent Caller** tile to your quick settings to pause/resume from the notification shade.

### 5. Silence unknown callers
Turn on **Silence unknown callers** to silence any number that isn't saved in your contacts — great against spam calls.

### 6. Let urgent calls through
Turn on **Let repeat callers through**. In **Settings**, use the **Within** slider (1–15 min) — if someone calls again within that time, the second call rings normally.

### 7. Only silence at certain times
Open **Settings** (⚙ icon at the top) → **Only silence at certain times**, then set **From**, **Until** and the weekdays. Outside those hours everyone rings.

### 8. After a silenced call
In **Settings**:
- **Notify me** — a quiet notification tells you who called and why it was silenced.
- **Text them back** — sends your auto-reply **Message** by SMS (only to people on your list, never to unknown numbers).

### 9. See silenced calls
Tap the 🕘 **history** icon at the top to see **Silenced calls**. Use the clear button to wipe the history — **Undo** brings it back.

### 10. Back up your list
**Settings → Export to a file** saves your list and settings as JSON wherever you choose. **Restore from a file** brings them back (it replaces the current list).

---

## 🔐 Permissions explained

| Permission | Why it's needed | When it's asked |
|---|---|---|
| **Call screening role** | Silence calls before they ring, and decline calls | From the status card (Android 10+) |
| **Contacts** | The contact picker, and knowing who is "unknown" | When you add a contact |
| **Phone + Call log** | Fallback mode only — reading the incoming number | Only if call screening isn't used |
| **Do Not Disturb access** | Fallback mode only — muting the ringer | Only if call screening isn't used |
| **Notifications** | The quiet "call silenced" notification | When you turn on *Notify me* |
| **SMS** | Auto-reply | When you turn on *Text them back* |
| **Vibrate** | Vibrate-only contacts | Granted at install |

With call screening active, the fallback permissions aren't needed and their buttons are hidden.

---

## 🛡 Privacy & security

- **No internet access** — the app has no network code; nothing is uploaded anywhere.
- **No record of numbers you didn't choose** — repeat-caller detection stores only salted SHA-256 hashes, never plain numbers.
- **Not in cloud backups** — your silenced list is kept out of Google backup and device transfer; use Export if you want a copy.
- **Can't be tricked into muting your phone** — the app checks with Android that the line is really ringing, and a safety alarm always restores the ringer within two minutes.
- **Auto-reply is rate-limited** — one SMS per caller per 30 minutes, so a run of calls can't become a run of charges.

---

## 🛠 Tech stack

| Layer | Technology |
|---|---|
| UI | **Flutter** (Material 3, colours seeded from the wallpaper) |
| State | `ChangeNotifier` shared by every screen |
| Native layer | **Kotlin** — `CallScreeningService`, `PHONE_STATE` receiver, quick settings `TileService` |
| Bridge | Flutter **MethodChannel** |
| Storage | Native `SharedPreferences` (works even when the Flutter engine isn't running) |
| Contacts | `flutter_contacts` |
| Backup | System file picker (`ACTION_CREATE_DOCUMENT` / `ACTION_OPEN_DOCUMENT`) |
| Testing | Flutter tests + Kotlin unit tests for the rule logic |

**How it works:** Android starts the screening service when a call comes in — even if the app is closed. A single decision engine (`Decision.kt`) checks the master switch, active hours, the repeat window, your list and the unknown-caller setting, and both the screening and fallback paths use it, so they always agree.

---

## 🧑‍💻 Build it from source

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart 3+)
- Android Studio or VS Code with the Flutter extension
- A real Android phone (call screening can't be tested properly on an emulator)

### Run

```bash
git clone https://github.com/PoojaSolanki14/silent_caller.git
cd silent_caller
flutter pub get
flutter run
```

### Useful commands

```bash
flutter analyze               # static analysis
flutter test                  # Flutter tests
flutter build apk --release   # installable APK
adb logcat -s SilentCaller    # watch each call's decision live
```

The APK is created at `build/app/outputs/flutter-apk/app-release.apk`.
For your own release key, create `android/key.properties` (git-ignored); without it the release build is signed with the debug key.

> On Xiaomi phones `flutter install` may fail with `INSTALL_FAILED_USER_RESTRICTED` — enable **Install via USB** in Developer options, or use `adb install -r <apk>`.

The full technical write-up — how calls are silenced, the security design and notes for publishing — is in **[docs/DEVELOPER_GUIDE.md](docs/DEVELOPER_GUIDE.md)**.

---

## 📁 Project structure

```
silent_caller/
├── apk/                         # Ready-to-install APK
├── screenshots/                 # Images used in this README
├── lib/
│   ├── main.dart                # App shell and Material 3 theme
│   └── src/
│       ├── home_page.dart       # Status card, switches, silenced contacts
│       ├── settings_page.dart   # Active hours, repeat window, notify, auto-reply, backup
│       ├── history_page.dart    # Silenced calls
│       ├── pick_contact_page.dart
│       ├── app_state.dart       # Shared state
│       ├── models.dart          # Rules, actions, schedule, settings
│       ├── native_bridge.dart   # MethodChannel wrapper
│       └── widgets.dart
├── android/app/src/main/kotlin/com/example/silent_caller/
│   ├── SilentCallScreeningService.kt   # Primary path (Android 10+)
│   ├── PhoneStateReceiver.kt           # Fallback path
│   ├── Decision.kt                     # Decides what happens to each call
│   ├── Aftermath.kt                    # History, vibration, notification, SMS
│   ├── RingerGuard.kt                  # Mutes and always restores the ringer
│   ├── SilentTileService.kt            # Quick settings tile
│   ├── Store.kt / Roles.kt / MainActivity.kt
├── tool/make_icons.py           # Generates the launcher and tile icons
└── docs/                        # Developer guide
```

---

## ❓ FAQ & troubleshooting

**"App not installed" error**
An older copy signed with a different key may already be installed. Uninstall the old Silent Caller first, then install again.

**Play Protect warns about the app**
Normal for apps installed outside the Play Store, especially call apps. Tap **More details → Install anyway**.

**A silenced contact's call still rang**
Check the card says **Active**, the **Silencing** switch is on, and you're inside your **active hours**. If **Let repeat callers through** is on, a second call within the window rings on purpose. In fallback mode a split-second of ringtone can slip through — use call screening on Android 10+.

**"Decline" is greyed out**
Declining needs call screening mode. Tap **Set as call screening app** on the status card.

**I don't see the screening option**
It needs Android 10 or newer. On older versions the app uses fallback mode.

**Contacts list is empty**
Allow the Contacts permission — tap **Open settings** on the picker screen.

**Auto-reply isn't sending**
Allow the SMS permission, and remember it only replies to contacts on your list (never unknown numbers), once per 30 minutes.

---

## 📜 License

**Copyright © 2026 Pooja Solanki. All rights reserved.**

You are welcome to **view** this code and **install the app** for personal use. You may **not** copy, modify, reuse, publish, sell or submit this project (or any part of it) as your own without written permission. See [LICENSE](LICENSE) for the full terms.

---

<div align="center">

Made with ❤️ using Flutter by **[Pooja Solanki](https://github.com/PoojaSolanki14)**

</div>
