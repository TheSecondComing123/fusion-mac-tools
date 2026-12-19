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
