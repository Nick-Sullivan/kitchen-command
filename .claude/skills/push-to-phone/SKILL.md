---
name: push-to-phone
description: Build the app as a local debug APK and install it on the user's phone over wireless debugging (adb over Wi-Fi), keeping its saved recipes. Use when the user asks to put, push or install the current app on their phone.
---

# Pushing the app to the phone

A debug build from this laptop. Debug builds are a separate app,
`com.nicksullivan.cooking_app.debug`, labelled "Kitchen Command (debug)", so it
installs next to the Play copy (`com.nicksullivan.cooking_app`) and never
touches its recipes. The two apps don't share recipes. `adb install -r`
keeps the debug app's own data (`recipes.json` and `images/`).

adb is at `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe` (not on PATH).
Use the Bash tool with `export MSYS_NO_PATHCONV=1` first. The phone's
address and ports are personal: never write them into the repo.

## 1. Connect over Wi-Fi

The phone and the laptop must be on the same Wi-Fi. On the phone:
Settings → System → Developer options → **Wireless debugging** on.

1. `adb devices -l`. If the phone is listed (adb often finds a phone it has
   paired with before over mDNS), go to step 2.
2. Otherwise ask the user for the **IP address & Port** shown at the top of
   the Wireless debugging screen, then `adb connect <ip>:<port>`. The port
   changes every time wireless debugging is switched on.
3. If it refuses because the laptop isn't paired (the first time, or after
   "Forget"), the user taps **Pair device with pairing code**, which shows a
   different `<ip>:<port>` and a 6-digit code. Run
   `adb pair <ip>:<pairing port> <code>`, then `adb connect` as in step 2.
   The code only works while that dialog is open.

If the emulator is also running, give every later command `-s <serial>`,
using the phone's serial from `adb devices` (`<ip>:<port>`, or
`adb-<id>._adb-tls-connect._tcp`).

## 2. Build

With `flutter analyze` and `flutter test` already green:

```bash
flutter build apk --debug
```

The APK is `build/app/outputs/flutter-apk/app-debug.apk`.

## 3. Install

```bash
adb -s <serial> install -r build/app/outputs/flutter-apk/app-debug.apk
```

- `Success` is what you want. Check with
  `adb -s <serial> shell dumpsys package com.nicksullivan.cooking_app.debug | grep lastUpdateTime`.
- `INSTALL_FAILED_UPDATE_INCOMPATIBLE` means the debug app on the phone was
  signed with another machine's debug key. Only uninstalling fixes that, and
  **it deletes the debug app's recipes**. Stop and ask the user before
  uninstalling.
- Never `pm clear` or uninstall to get past an error: both wipe the recipes.
- Never touch `com.nicksullivan.cooking_app` (no `.debug`): that's the Play
  copy with the user's real recipes.

## 4. Start it (optional)

```bash
adb -s <serial> shell am start -n com.nicksullivan.cooking_app.debug/com.nicksullivan.cooking_app.MainActivity
```

The user checks the new build themselves. If taps are needed, first check
the phone is awake (`dumpsys power | grep mWakefulness`) and the app is in
front (`dumpsys window | grep mCurrentFocus`). Never send taps to another
app.

## Gotchas

- Wireless debugging switches itself off when the phone changes Wi-Fi or
  restarts: switch it on again and reconnect (step 1.2).
- The connection drops when the phone sleeps for a while; `adb connect`
  again.
