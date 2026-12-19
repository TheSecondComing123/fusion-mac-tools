#!/bin/zsh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
cd "${0:A:h}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
sdk=$(xcrun --sdk macosx --show-sdk-path)
mkdir -p build
xcrun clang -isysroot "$sdk" -target arm64-apple-ios16.0-macabi -fobjc-arc -O2 -Wall \
   -iframework "$sdk/System/iOSSupport/System/Library/Frameworks" \
   -L"$sdk/System/iOSSupport/usr/lib" -framework Foundation -framework UIKit \
   main.m Speed.m Tuning.m Controls.m Backup.m -framework CoreGraphics -framework QuartzCore -o build/FusionMac
lipo build/FusionMac -verify_arch arm64
print 'Host built. Run Mac/install.py --move to migrate an installed game.'
