---
name: verify
description: How to smoke-test this app end-to-end on the Android emulator — build/launch/drive recipe and gotchas.
---

# Verifying cooking_app on a device

Android is the primary surface (no windows/ or web/ targets). Real surface =
Android emulator.

## Launch

Builds run in WSL; the emulator and adb are the Windows ones. WSL's own
`flutter emulators`, `flutter run` and adb don't see them. Start each Bash call
that uses `adb` with:

```bash
adb() { /mnt/c/Users/nickd/AppData/Local/Android/Sdk/platform-tools/adb.exe "$@"; }
```

An emulator is usually already running, so check `adb devices` first. If it
isn't listed, launch it:

```bash
cd /mnt/c/Users/nickd && (nohup /mnt/c/Users/nickd/AppData/Local/Android/Sdk/emulator/emulator.exe \
  -avd Pixel_3a_API_34_extension_level_7_x86_64 > /dev/null 2>&1 &)
# wait for: adb -s emulator-5554 shell getprop sys.boot_completed -> 1
```

Build and install, from the repo root:

```bash
ANDROID_SERIAL=emulator-5554 mise run push-to-phone
```

Always name the emulator, here and as `adb -s emulator-5554` in the commands
below: the user's phone is often connected too. The install keeps app data, so
this is also how to test upgrading from an older build.

Package id of debug builds: `com.nicksullivan.kitchen_command.dev` (label
"Kitchen Command (dev)"). Release builds are `com.nicksullivan.kitchen_command`.
Recipes saved under one are not visible to the other.

## Drive & observe

- Screenshot: `adb -s emulator-5554 exec-out screencap -p > shot.png`
- Tap: `adb -s emulator-5554 shell input tap X Y` (Pixel 3a: 1080x2220)
- Saved data: `adb -s emulator-5554 shell run-as <pkg> cat app_flutter/recipes.json` (photos in `app_flutter/images/`)

- Relaunch: `adb -s emulator-5554 shell am force-stop <pkg> && adb -s emulator-5554 shell am start -n <pkg>/com.nicksullivan.kitchen_command.MainActivity`
  (the activity keeps the un-suffixed name, so `<pkg>/.MainActivity` fails
  on debug builds)

## Gotchas

- The user also uses the emulator between runs — save
  `app_flutter/recipes.json` before driving the UI and restore anything you
  changed afterwards.
- Before tapping, confirm the app is in front:
  `adb -s emulator-5554 shell dumpsys activity activities | grep -m1 topResumedActivity`.
- `adb -s emulator-5554 shell input text` goes through the device shell: `>`, `<`, `|`, `(`,
  quotes etc. get interpreted.
