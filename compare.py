"""Read-only comparison of an English Standard APK with an installed Mac port."""
# SPDX-License-Identifier: AGPL-3.0-only
import argparse
import hashlib
import plistlib
from pathlib import Path
from zipfile import ZipFile, BadZipFile

STANDARD = "41c0581ea995ff85943453d7391f027841114ac4d4879f8511693a9c75dfc01b"
DATA = "assets/bin/Data/data.unity3d"


def digest(stream):
    result = hashlib.sha256()
    for chunk in iter(lambda: stream.read(1024 * 1024), b""):
        result.update(chunk)
    return result.hexdigest()


def unity_version(stream):
    fields = stream.read(128).split(b"\0")
    if fields[0] != b"UnityFS":
        raise ValueError("Unexpected Unity data header")
    return next(field.decode("ascii") for field in fields if field.startswith(b"20"))


def compare(apk, app):
    contents = app / "Contents"
    game = contents / "Resources/game"
    with (contents / "Info.plist").open("rb") as stream:
        info = plistlib.load(stream)
    if info["CFBundleIdentifier"] != "dev.kotib.pvzf-macos":
        raise ValueError("Unexpected Mac application")
    print("Mac version:", info["CFBundleShortVersionString"])
    with apk.open("rb") as stream:
        if digest(stream) != STANDARD:
            raise ValueError("Expected the 4.2 English Standard prerelease 11 checksum")
    with ZipFile(apk) as archive:
        with archive.open(DATA) as source, (game / DATA).open("rb") as local:
            print("Unity versions (APK, Mac):", unity_version(source), unity_version(local))
        libraries = sorted(name for name in archive.namelist()
                           if name.startswith("lib/arm64-v8a/") and name.endswith(".so"))
        if not libraries:
            raise ValueError("No ARM64 libraries found")
        differences = False
        for name in libraries:
            target = game / Path(name).name
            result = "absent on Mac"
            if target.is_file():
                with archive.open(name) as source, target.open("rb") as local:
                    result = "identical" if digest(source) == digest(local) else "different"
            print(target.name, result)
            differences |= result != "identical"
        return 2 if differences else 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("--app", type=Path, default=Path.home() / "Applications/PvZ Fusion.app")
    args = parser.parse_args()
    try:
        raise SystemExit(compare(args.apk, args.app))
    except (OSError, ValueError, BadZipFile, KeyError, StopIteration) as error:
        parser.exit(1, f"Comparison failed: {error}\n")
