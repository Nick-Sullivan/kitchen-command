---
name: verify
description: How to smoke-test this app end-to-end on the Android emulator — build/launch/drive recipe and gotchas.
---

# Verifying cooking_app on a device

Android is the primary surface (no windows/ or web/ targets). Real surface =
Android emulator.

## Launch

```
flutter emulators --launch Pixel_3a_API_34_extension_level_7_x86_64
# wait for: adb shell getprop sys.boot_completed -> 1
flutter run -d emulator-5554 --debug
```

adb lives at `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe` (not on PATH).
Package id of debug builds: `com.nicksullivan.kitchen_command.dev` (label
"Kitchen Command (dev)"). Release builds are `com.nicksullivan.kitchen_command`.
Recipes saved under one are not visible to the other.

An emulator is usually already running. Check `adb devices` via that full
path before launching one, and never conclude "no emulator" from a bare `adb`
or from `flutter emulators`.

Install a build with `mise run build-dev` then
`adb install -r build/app/outputs/flutter-apk/app-debug.apk`; `-r` keeps app
data, so this is also how to test upgrading from an older build.

## Drive & observe

- Screenshot: `adb exec-out screencap -p > shot.png`
- Tap: `adb shell input tap X Y` (Pixel 3a: 1080x2220)
- Saved data: `adb shell run-as <pkg> cat app_flutter/recipes.json` (photos in `app_flutter/images/`)

- Relaunch: `adb shell am force-stop <pkg> && adb shell am start -n <pkg>/com.nicksullivan.kitchen_command.MainActivity`
  (the activity keeps the un-suffixed name, so `<pkg>/.MainActivity` fails
  on debug builds)

## Gotchas

- PowerShell tool transport sometimes strips double quotes in multi-line
  commands — use the Bash tool for adb work.
- Git Bash mangles `/data/...` into `C:/Program Files/Git/data/...`;
  `export MSYS_NO_PATHCONV=1` first.
- The user also uses the emulator between runs — save
  `app_flutter/recipes.json` before driving the UI and restore anything you
  changed afterwards.
- Before tapping, confirm the app is in front:
  `adb shell dumpsys activity activities | grep -m1 topResumedActivity`.
- `adb shell input text` goes through the device shell: `>`, `<`, `|`, `(`,
  quotes etc. get interpreted.
