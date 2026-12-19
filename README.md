# Fusion Mac Tools

An unofficial macOS command-line companion for the English Apple Silicon build of PvZ Fusion. Manage display and input settings, back up progress, and move generated caches aside when troubleshooting.

## Getting started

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

AGPL-3.0-only covers this companion. No game, port binaries, translation or game assets are included. The Fusion team created the game. [Jakhongir Ganiev](https://jakhongir.dev) created the [Mac port](https://github.com/ganiyevuz/PvZ-Fusion-macOS). [silvershadowkat](https://github.com/silvershadowkat/pvzf-android-translation) provided the English translation. See upstream credits for other contributors.

## Experimental Mac player integration

Editor and Runtime contain original Unity scripts. They require a Unity source project. They cannot change an installed app or APK. No game project, translation or compiled player is included.

For a project with both folders under Assets, select macOS as the active platform and use **Build → Apple Silicon Player**. The editor script builds enabled scenes into a fresh Builds subdirectory, uses the Release IL2CPP compiler and Metal on Unity 2022.3, checks the player executable for ARM64 with lipo and restores the previous settings. The architecture key follows [this Unity editor example](https://dev.to/clpsplug/how-to-force-unity-to-target-x64-or-arm64-for-macos-builds-2e5a). Plugins and in-game behavior need separate testing.

MacStartup registers on Mac player launch and attaches SpeedControl on each single-scene load, including menus. Additive loads do not create another controller. The component changes Unity's scaled time. Unscaled timers and audio playback stay independent.

| Key | Action |
| --- | --- |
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
