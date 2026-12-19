# Fusion Mac

Standalone ARM64 Mac Catalyst app for English Fusion 4.2. Fusion Mac loads its own bundled Unity framework and data, uses Metal, and adjusts the game clock through IL2CPP. Once installed, it runs with PlayCover closed or removed. This repository contains the original host and migration code only.

## Build and migrate

Building requires Apple Silicon, Xcode, Python 3 and a trusted local game installation. The first migration expects `~/Applications/PvZ Fusion EN.app` with the English 4.2.0 data and Catalyst-compatible Unity framework. Tested with [English revision 2](https://github.com/ArmanNAA/pvzfusionipa/releases/tag/v4.2-en-r2) previously prepared for Catalyst. Subsequent updates use the files inside Fusion Mac. Raw iOS and Android packages are unsupported.

**The migration moves the game files. The old launcher will stop working.** Keep the original installer and back up saves. Quit both games and PlayCover, then run these commands from the repository root.

```sh
./Mac/build.zsh
./Mac/install.py
./Mac/install.py --move
open "$HOME/Applications/Fusion Mac.app"
```

The first installer invocation only checks prerequisites. The second moves the framework and data on the same volume, signs the app locally, verifies the signature, and replaces the host. It prints a staging folder containing the previous host if present. An installation error triggers a rollback. Avoid interrupting the move. After a successful launch, only Fusion Mac is required for play. Old shortcuts and the previous host contain no game data.

## Controls

Click the sliders beside the FPS counter or press **Option + M**. The controls have four tabs. Battle offers seven game speeds, pause, window fit and the FPS display. Performance controls the frame limit and render scale. Effects lets you adjust flashes, shake, damage indicators, Solar Star effects, menu animations and the boss health bar. Saves makes a local backup. Opening the controls leaves the clock running.

| Shortcut | Action |
| --- | --- |
| Option + M | Open or close Fusion controls |
| Option + B | Toggle the Busy waves preset |
| Option + P | Pause or resume a pause started by Fusion controls |
| Option + Left | Decrease speed |
| Option + Right | Increase speed |
| Option + Down | Restore the starting rate |
| Option + F | Toggle a 60 FPS cap or the display rate up to 120 FPS |
| Option + H | Toggle the live Unity frame counter and simulation speed |
| Option + W | Resize and center the window for a 16:9 game area |

Frame cap and counter preferences persist between launches. The counter samples Unity frames each second, independently of the simulation multiplier. Actual frame rate depends on scene complexity and the display.

### Crowded boards

**Busy waves** switches the Unity render scale to 60% on each axis and turns off five visual options. Toggle it again to restore the previous scale setting and effects, even after restarting. The lower scale can soften the picture. It reduces the number of pixels in the scaled render target to about 36% of full size. UI, post-processing and simulation can still dominate frame time.

**Auto** starts at 100% and checks measured frame rate once per second while playing. Two consecutive readings below 86% of the frame limit reduce scale by ten percentage points, down to 60%. Sustained recovery raises it again. A short cooldown limits switching. Select 60%, 80% or 100% for a fixed scale. Select 30 FPS, 60 FPS or High refresh independently of the game speed. For CPU-heavy battles try the 60 FPS limit and a lower game speed. Rendering fewer pixels cannot reduce every simulation cost.

Run the pacing tests with `clang -Wall -Werror tests/pacing.c -o /tmp/fusion-pacing && /tmp/fusion-pacing`.

### Saves and permissions

Fusion Mac runs in its own Mac app sandbox. No external game-folder permission is required. Local saves are under `~/Library/Containers/io.github.thesecondcoming123.FusionMac/Data/Documents`. The migration keeps the existing Fusion Mac profile separate from the iOS profile. Use the game's Save Level action before backing up an active battle. **Saves → Back up saved games** verifies a timestamped snapshot of the files on disk in the app container’s Library/Application Support/Fusion Backups directory. Use **Copy backup folder path** and Finder’s Go to Folder shortcut (Shift + Command + G) to find it. These backups share the sandbox with the game. Keep a separate copy before deleting the container. To restore, quit Fusion Mac, move the current Documents folder somewhere safe and put a snapshot in its place, renaming it Documents.

### Gameplay

The steps are 0.25×, 0.5×, 1×, 1.5×, 2×, 3× and 4×. A brief overlay shows the requested rate. The in-game menu has its own narrower slider. Changing scenes or using that slider can replace the override. A paused clock stays paused. When focus is lost, the app restores the previous rate if it still owns the change. Audio and unscaled animations can keep their normal speeds.

To measure the in-game clock, launch with `--measure` and capture standard error. Each rate change logs the ratio of elapsed Unity scaled time to unscaled time after one second. Leave each rate in effect for over a second. The separate Unity test scene below exercises the C# reference implementation only.

## Legacy 4.0.5 companion

The following shell commands and backup paths apply only to the older 4.0.5 app. They do not manage Fusion Mac 4.2.

Install [Jakhongir Ganiev’s Mac port](https://github.com/ganiyevuz/PvZ-Fusion-macOS) separately. The upstream app uses an ad-hoc signature and may fail Gatekeeper assessment. This tool does not launch the game or override macOS security checks.

Quit Fusion before changing settings or backing up. In Terminal, run these commands from the cloned repository.

```sh
./fusion status
./fusion set fps 120
./fusion set sharpen on
./fusion set music off
./fusion set hide-metal on
./fusion set shortcuts on
./fusion set updates on
./fusion backup
```

Use 60 or 120 for fps. This controls rendering, not simulation speed. A 120 Hz display is needed to see all 120 frames. Other settings accept on or off. Use `default` in place of any value to clear that override. Check the View menu after reopening. Some shortcuts depend on game version.

## Save recovery

Backups go in dated folders under `~/PvZ Fusion Backups`. Each copy is compared with the original. To restore, quit Fusion, move the current `~/Library/Application Support/pvzf/pvzf-macos` folder somewhere safe and copy the chosen backup’s `saves` folder into its place under the name `pvzf-macos`.

If you suspect stale caches, `./fusion reset-cache` first verifies a full backup, then moves only the il2cpp and UnityShaderCache directories alongside the backup. The next launch may take longer. This is a troubleshooting step, not a game patch.

## Compatibility and testing

Targets 4.0.5-release-4 and preference domain `dev.kotib.pvzf-macos`. Preference keys were identified from the Mac build. Run `./test.zsh` with Fusion closed to test isolated preference writes, input validation, backup and cache handling. In-game effects remain unverified.

## Credits and license

AGPL-3.0-only covers the original host and tools in this repository. The 4.2 English build is from [ArmanNAA](https://github.com/ArmanNAA/pvzfusionipa), based on [Wuchangchangchang’s iOS project](https://github.com/Wuchangchangchang/PvZRH-4.2-iOS) and [Teyliu’s translation](https://github.com/Teyliu/PVZF-Translation). No game, port binaries, translation or game assets are included. The Fusion team created the game. [Jakhongir Ganiev](https://jakhongir.dev) created the [Mac port](https://github.com/ganiyevuz/PvZ-Fusion-macOS). [silvershadowkat](https://github.com/silvershadowkat/pvzf-android-translation) provided the English translation. See upstream credits for other contributors.

## Separate Unity source-project integration

Editor and Runtime contain original Unity scripts. They require a Unity source project. They cannot change an installed app or APK. No game project, translation or compiled player is included.

For a project with both folders under Assets, select macOS as the active platform and use **Build → Apple Silicon Player**. The editor script builds enabled scenes into a fresh Builds subdirectory, uses the Release IL2CPP compiler and Metal on Unity 2022.3, checks the player executable for ARM64 with lipo and restores the previous settings. The architecture key follows [this Unity editor example](https://dev.to/clpsplug/how-to-force-unity-to-target-x64-or-arm64-for-macos-builds-2e5a). Plugins and in-game behavior need separate testing.

MacStartup registers on Mac player launch and attaches SpeedControl on each single-scene load, including menus. Additive loads do not create another controller. The component changes Unity's scaled time. Unscaled timers and audio playback stay independent.

| Key | Action |
| --- | --- |
| Option + M | Open or close Fusion controls |
| Option + B | Toggle the Busy waves preset |
| Option + P | Pause or resume a pause started by Fusion controls |
| Option + Left | Step down |
| Option + Right | Step up |
| Option + Down | Return to the previous game-controlled rate |

Steps are 0.25×, 0.5×, 1×, 1.5×, 2×, 3× and 4×. A zero time scale stays paused. Disabling the component or losing focus restores the original scale if the current rate still matches the last override. Test gameplay, physics and input conflicts before shipping.

### Testing on Apple Silicon

Use Unity 2022.3.62f3 for Apple Silicon with Mac IL2CPP support. The standalone test uses Xcode and requires an active Unity editor license. Run these commands in the repository root.

```sh
dotnet run --project tests
./smoke.zsh
```

The first command uses .NET 10 to compile the editor, runtime and test scene against the installed Unity assemblies and run 13 rate checks. Set `-p:UnityDir=/path/to/Unity.app/Contents/Managed/UnityEngine` for a custom location.

The second command generates a fresh isolated Unity project under `ClockProbe.*`, builds a small windowed player and runs it. Set `UNITY_EDITOR` to the Unity executable if installed elsewhere. The player checks Metal, IL2CPP, automatic registration, pause, reset and the ratio of scaled to unscaled elapsed time at six rates. It exercises the controller directly. Keyboard input and Fusion gameplay require separate testing. Each test project retains its build and logs locally and is ignored by Git.

## Compare the English APK with the Mac build

Run `python3 compare.py /path/to/game.apk` with [4.2 English Standard prerelease 11](https://github.com/silvershadowkat/pvzf-android-translation/releases/tag/v4.2-release-11). Pass `--app "/Applications/PvZ Fusion.app"` if installed system-wide. The tool verifies the APK checksum and compares ARM64 libraries without extracting or running them. Exit 1 indicates an input error, 2 indicates library differences, and 0 means the compared libraries match. Matching libraries alone cannot establish playability.

Both tested packages report Unity 2022.3.62f1c1. The 4.0.5-release-4 Mac build has different Unity and IL2CPP libraries and lacks the Android translation plugin. No 4.2 Mac executable is included.
