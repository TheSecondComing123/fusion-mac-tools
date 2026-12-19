#!/usr/bin/env python3
"""Consolidate an existing local installation, without downloading or duplicating game files."""
# SPDX-License-Identifier: AGPL-3.0-only
import argparse
import plistlib
import shutil
import subprocess
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
APPS = Path.home() / "Applications"
TARGET = APPS / "Fusion Mac.app"
LEGACY = APPS / "PvZ Fusion EN.app"
FRAMEWORK = Path("Frameworks/UnityFramework.framework")
GAME = Path("Resources/Game.bundle")
HOST_ID = "io.github.thesecondcoming123.FusionMac"


def check(condition, message):
    if not condition:
        raise SystemExit(message)


def run(*args):
    subprocess.run(args, check=True)


def info(folder):
    return plistlib.loads((folder / "Info.plist").read_bytes())


def preflight():
    check((HERE / "build/FusionMac").is_file(), "Build the Mac host first.")
    for process in ("FusionMac", "PvZFusionEN", "PlayCover"):
        status = subprocess.run(["pgrep", "-x", process], stdout=subprocess.DEVNULL)
        check(status.returncode == 1, f"Quit {process} before migrating.")
    check(not TARGET.is_symlink() and not LEGACY.is_symlink(), "Expected local app folders.")
    if TARGET.exists():
        check(info(TARGET / "Contents")["CFBundleIdentifier"] == HOST_ID, "Unexpected target app.")
    installed = TARGET / "Contents"
    if (installed / GAME / "Data").is_dir():
        data = installed / GAME / "Data"
        framework = installed / FRAMEWORK
    else:
        metadata = info(LEGACY)
        check(metadata["CFBundleIdentifier"] == "com.pvzfusion.en.ios" and
              metadata["CFBundleShortVersionString"] == "4.2.0", "Expected English Fusion 4.2.")
        data = LEGACY / "Data"
        framework = LEGACY / FRAMEWORK
    check((data / "Raw/Localization/English").is_dir(), "English data missing.")
    check((data / "Managed/Metadata/global-metadata.dat").is_file(), "Unity metadata missing.")
    for folder in (framework, data):
        check(folder.resolve() == folder and not any(f.is_symlink() for f in folder.rglob("*")),
              f"Unexpected linked files in {folder}")
        check(folder.stat().st_dev == APPS.stat().st_dev, "Requires a same-volume move.")
    binary = framework / "UnityFramework"
    run("codesign", "--verify", "--strict", framework)
    run("lipo", binary, "-verify_arch", "arm64")
    deps = subprocess.check_output(["otool", "-L", binary], text=True)
    check(not any(name in deps for name in ("PlayTools", "PlayCover", "PlayShadow")),
          "Framework requires a third-party loader.")
    return data, framework


def migrate(data, framework):
    work = Path(tempfile.mkdtemp(prefix=".FusionMac-", dir=APPS))
    print("Migration directory:", work, flush=True)
    stage = work / TARGET.name
    contents = stage / "Contents"
    for folder in ("MacOS", "Frameworks", GAME):
        (contents / folder).mkdir(parents=True)
    shutil.copy2(HERE / "Info.plist", contents)
    shutil.copy2(HERE / "Game.plist", contents / GAME / "Info.plist")
    shutil.copy2(HERE / "build/FusionMac", contents / "MacOS")
    moves = []

    def move(src, dest):
        check(not dest.exists() and not dest.is_symlink(), f"Destination occupied: {dest}")
        src.rename(dest)
        moves.append((src, dest))

    try:
        move(data, contents / GAME / "Data")
        move(framework, contents / FRAMEWORK)
        run("codesign", "--sign", "-", "--entitlements", HERE / "sandbox.plist", stage)
        run("codesign", "--verify", "--deep", "--strict", stage)
        if TARGET.exists():
            move(TARGET, work / "previous-host")
        move(stage, TARGET)
        run("codesign", "--verify", "--deep", "--strict", TARGET)
    except BaseException:
        for before, after in reversed(moves):
            after.rename(before)
        raise
    print("Installed:", TARGET)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--move", action="store_true",
                        help="Move data and framework into Fusion Mac. The old launcher will stop working.")
    args = parser.parse_args()
    sources = preflight()
    if args.move:
        migrate(*sources)
    else:
        print("Preflight passed. Would move:", *sources, sep="\n")
