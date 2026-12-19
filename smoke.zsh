#!/bin/zsh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
cd "${0:A:h}"
editor="${UNITY_EDITOR:-/Applications/Unity/Hub/Editor/2022.3.62f3/Unity.app/Contents/MacOS/Unity}"
[[ -x "$editor" ]] || { print -u2 "Missing Unity at $editor"; exit 1; }
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
project=$(mktemp -d "$PWD/ClockProbe.XXXXXXXX")
print "Test project: $project"
mkdir -p "$project"/{Assets,Packages,ProjectSettings}
cp -R Editor Runtime SmokeTest/ClockProbe.cs "$project/Assets/"
cp SmokeTest/Editor/BuildProbe.cs "$project/Assets/Editor/"
print '{"dependencies":{"com.unity.modules.imgui":"1.0.0"}}' > "$project/Packages/manifest.json"
"$editor" -batchmode -quit -projectPath "$project" -buildTarget StandaloneOSX \
    -executeMethod BuildProbe.Run -logFile "$project/build.log" || {
    tail -n 16 "$project/build.log" >&2
    exit 1
}
players=("$project"/Builds/*/Player.app/Contents/MacOS/*)
(( ${#players} == 1 ))
lipo -archs "$players[1]"
"$players[1]" -logFile "$project/player.log" || {
    tail -n 16 "$project/player.log" >&2
    exit 1
}
grep -E 'Renderer:|Clock:|PASS Metal' "$project/player.log"
grep -q 'PASS Metal IL2CPP clock' "$project/player.log"
