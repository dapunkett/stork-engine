# Building Stork Engine for Android

The Windows build is completely unaffected by anything on this page: every Android-only
change is guarded by `if="android"` / `unless="android"` / `#elseif mobile` / `#if IMGUI_ENABLED`.

## Requirements

| Thing | Where it was set up |
| --- | --- |
| Android SDK | `C:\Android\sdk` (platforms android-30..36, build-tools 36.0.0, cmdline-tools) |
| Android NDK | `C:\Android\sdk\ndk\27.0.12077973` (r27) — also r28 installed |
| JDK | `C:\Android\jbr` (OpenJDK 21, Android Studio JBR) |
| Haxe library | `extension-androidtools` (`haxelib install extension-androidtools`) |

Lime reads them from `~/.lime/config.xml`:

```xml
<config>
	<section id="defines">
		<set name="ANDROID_SETUP" value="true" />
		<set name="ANDROID_SDK" value="C:\Android\sdk" />
		<set name="ANDROID_NDK_ROOT" value="C:\Android\sdk\ndk\27.0.12077973" />
	</section>
</config>
```

## Build

```bat
set JAVA_HOME=C:\Android\jbr
set PATH=%JAVA_HOME%\bin;%PATH%

haxelib run lime rebuild android   :: builds lime's Android .so (arm64 + armv7) - once
haxelib run lime build android     :: builds the game
```

Output APK:

```
export\release\android\bin\app\build\outputs\apk\debug\StorkEngine-debug.apk
```

Install with `adb install -r <apk>`, or copy the APK to the phone and allow
"install unknown apps".

Verify the PC build after any project.xml change:

```bat
haxelib run lime build windows -nocffi
```

## project.xml (Android-only, all guarded)

- `<section if="android">` → `INTERNET` + `VIBRATE` permissions.
- `<haxelib name="extension-androidtools" if="android"/>` → JNI bridge used by
  `funkin.backend.system.Main` (`#if android` imports, `fixWorkingDirectory`).
- `VIDEO_CUTSCENES` (hxvlc) and `DISCORD_RPC` are `unless="android"` — neither has an
  Android backend.
- `packageName`/`package` = `com.storkengine.funkin`.

## Local patches inside `.haxelib` (NOT in git!)

`.haxelib/` is gitignored, so these edits live only in this checkout. **They are required
for the Android build** and are no-ops on Windows — re-apply them if you ever reinstall
the libraries:

1. `.haxelib/lime/git/project/Build.xml`
   - `-DglClearDepth=glClearDepthf` for GLES platforms: glad's `gles2.h` only declares
     `glClearDepthf`, so `OpenGLBindings.cpp` failed to compile for Android.
   - `<set name="LIME_IMGUI" value="1" if="LIME_SDL" unless="android"/>`: imgui has no
     GLES backend (and lime only defines `lime-imgui` on desktop anyway).
2. `.haxelib/lime/git/project/src/backend/sdl/SDLSystem.cpp`
   - `JNI::GetEnv()` was defined both here and in `src/system/JNI.cpp` (which is compiled
     with `if="android"`) → duplicate symbol at link time. Wrapped in `#ifndef ANDROID`.
3. `.haxelib/openfl/git/src/openfl/display3D/Context3D.hx:407`
   - `var bgraExtension:Dynamic = bgraExtension = ...` → "Unknown identifier" (this line
     only compiles on mobile). Changed to `var bgraExtension:Dynamic = gl.getExtension(...)`.

## Source changes for Android

- `source/funkin/backend/system/console/ConsoleUI.hx`: the `ImGuiFloat3Ptr` colour
  constants, the `consoleColors` map and `consoleColorToImColor()` are wrapped in
  `#if IMGUI_ENABLED` (their imports already were).

## Runtime notes

- Working directory is `Android/obb/com.storkengine.funkin/` (Android 12+) or
  `Android/data/com.storkengine.funkin/files/` (Android 11 and older) — see
  `Main.fixWorkingDirectory()`. Mods go into the `mods/` folder there (folder or `.zip`).
  Android 11+ restricts file-manager access to those folders, so push mods with `adb push`.
- Video cutscenes are compiled out (no hxvlc on Android); Discord RPC too.
- Touch controls: `Options.touchControls` + the 5 V-Slice schemes (already in the engine).
