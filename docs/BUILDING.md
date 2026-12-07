# Building Pocket Acres

The Godot project already has export presets for **Windows** and **Android** (`game/export_presets.cfg`).
Builds go to `builds/` (ignored by git).

## One-time setup (both platforms)
1. Open the project in Godot 4.7.
2. **Editor → Manage Export Templates → Download and Install** (about 1 GB, once per Godot version).

## Windows
**Project → Export… → Windows Desktop → Export Project** → `builds/windows/PocketAcres.exe`.

## Android (APK for your phone)
One-time:
1. Install **JDK 17** (e.g. Eclipse Temurin 17).
2. Install **Android Studio** (or just the Android command-line tools) and from its SDK Manager install:
   *Android SDK Platform-Tools*, *Android SDK Build-Tools 35*, *Android SDK Platform 35*, *Android SDK Command-line Tools*.
3. In Godot: **Editor → Editor Settings → Export → Android**: set *Java SDK Path* (the JDK folder) and
   *Android SDK Path* (usually `C:\Users\<you>\AppData\Local\Android\Sdk`). Godot creates a debug keystore for you.

Build:
1. On the phone: Settings → About phone → tap *Build number* 7 times → Developer options → turn on *USB debugging*.
2. Plug the phone in. In Godot, the **Android icon** appears top-right (Remote Deploy): click it to install and run.
   Or **Project → Export… → Android → Export Project** → `builds/android/PocketAcres.apk` and copy it to the phone.

For the Play Store later you'll need a release keystore and an AAB (`gradle_build/use_gradle_build=true`).

## Testing touch controls on a PC
Run with the `--touch` user argument to force the phone controls on:
`Godot_v4.7.2-stable_win64.exe --path game -- --touch`
(In the editor: **Project → Project Settings → Editor → Run → Main Run Args**: `-- --touch`.)
