#!/bin/zsh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
cd "${0:A:h}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
sdk=$(xcrun --sdk macosx --show-sdk-path)
sourceApp="$HOME/Applications/PvZ Fusion EN.app"
framework="$sourceApp/Frameworks/UnityFramework.framework"
[[ -f "$framework/UnityFramework" && -d "$sourceApp/Data/Raw/Localization/English" ]] || {
    print -u2 "Missing English game installation at $sourceApp"; exit 1
}
[[ $(plutil -extract CFBundleShortVersionString raw "$sourceApp/Info.plist") == 4.2.0 ]] || {
    print -u2 "Expected Fusion 4.2.0"; exit 1
}
codesign --verify --strict "$framework"
lipo "$framework/UnityFramework" -verify_arch arm64
if otool -L "$framework/UnityFramework" | grep -Eiq 'PlayTools|PlayCover|PlayShadow'; then
    print -u2 "This Unity framework requires PlayCover"; exit 1
fi
out="${1:-$PWD/build/Fusion Mac.app}"
[[ ! -e "$out" ]] || { print -u2 "Output already exists: $out"; exit 1; }
dest="$out/Contents"
mkdir -p "$dest/MacOS"
cp Info.plist "$dest/"
plutil -insert LocalGamePath -string "$sourceApp" "$dest/Info.plist"
xcrun clang -isysroot "$sdk" -target arm64-apple-ios16.0-macabi -fobjc-arc -O2 -Wall \
   -iframework "$sdk/System/iOSSupport/System/Library/Frameworks" \
   -L"$sdk/System/iOSSupport/usr/lib" -framework Foundation -framework UIKit \
   main.m Speed.m -framework CoreGraphics -framework QuartzCore -o "$dest/MacOS/FusionMac"
codesign --sign - --entitlements sandbox.plist "$out"
codesign --verify --strict "$out"
lipo "$dest/MacOS/FusionMac" -verify_arch arm64
