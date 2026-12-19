#!/bin/zsh
set -eu
cd "${0:A:h}"
FUSION_TEST_ROOT=$(mktemp -d)
export FUSION_TEST_ROOT
trap 'rm -rf -- "$FUSION_TEST_ROOT"' EXIT
./fusion set fps 120
./fusion status | grep -Fx 'FrameRate = 120'
if ./fusion set fps 300 2>/dev/null; then exit 1; fi
./fusion set fps default
./fusion status | grep -Fx 'FrameRate = app default'
for setting in music sharpen hide-metal shortcuts updates; do
    ./fusion set "$setting" on
    ./fusion set "$setting" off
done
[[ $(./fusion status | grep -c ' = 0$') == 5 ]]
mkdir -p "$FUSION_TEST_ROOT/saves"/{il2cpp,UnityShaderCache}
print game > "$FUSION_TEST_ROOT/saves/player"
print cached > "$FUSION_TEST_ROOT/saves/il2cpp/data"
./fusion reset-cache
[[ ! -d "$FUSION_TEST_ROOT/saves/il2cpp" && ! -d "$FUSION_TEST_ROOT/saves/UnityShaderCache" ]]
cmp "$FUSION_TEST_ROOT/saves/player" "$FUSION_TEST_ROOT"/backups/*/saves/player
cmp "$FUSION_TEST_ROOT"/backups/*/{il2cpp,saves/il2cpp}/data
if ./fusion set fps 60 extra 2>/dev/null; then exit 1; fi
mkdir "$FUSION_TEST_ROOT/mock"
printf '#!/bin/zsh\nexit 1\n' > "$FUSION_TEST_ROOT/mock/diff"
chmod +x "$FUSION_TEST_ROOT/mock/diff"
if PATH="$FUSION_TEST_ROOT/mock:$PATH" ./fusion backup 2>/dev/null; then exit 1; fi
verified=("$FUSION_TEST_ROOT"/backups/*/saves)
partial=("$FUSION_TEST_ROOT"/backups/*/incomplete)
(( ${#verified} == 1 && ${#partial} == 1 ))
print 'Tests passed'
