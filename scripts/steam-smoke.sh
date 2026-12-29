#!/bin/bash
# Exercise the packaged launcher with synthetic data and no network or games.
set -euo pipefail
cd "$(dirname "$0")/.."
app="$PWD/build/ArmArc.app"
cli="$app/Contents/MacOS/ArmArc"
[[ -x "$cli" ]] || { echo "Run ./scripts/desktop.sh first" >&2; exit 1; }
codesign --verify --deep --strict "$app"
work=$(mktemp -d "$PWD/build/steam-test-XXXXXXXX")
echo "Steam fixtures and evidence in $work"
export HOME="$work/Home with spaces"
support="$HOME/Library/Application Support"
main="$support/Steam/steamapps"
other="$HOME/My other library"
win="$support/OneClick/SteamBottle/drive_c/Program Files (x86)/Steam/steamapps"
client="$HOME/Applications/OneClick.app/Contents/MacOS"
mkdir -p "$main" "$other/steamapps" "$win" "$client"
# A file marker for discovery. There is no runnable client in this test.
touch "$client/OneClick"
printf '<plist/>' > "$client/../Info.plist"
printf '"libraryfolders" { "1" { "path" "%s" "apps" { "4" "100" } } }\n' "$other" > "$main/libraryfolders.vdf"
write_manifest() {
  printf '"AppState" { "appid" "%s" "StateFlags" "%s" "buildid" "11" "name" "%s" }\n' \
    "$2" "$3" "$4" > "$1/appmanifest_$2.acf"
}
write_manifest "$main" 1 6 Alpha
write_manifest "$main" 5 2 Uninstalled
write_manifest "$win" 1 4 Shadow
write_manifest "$win" 2 4 Bravo
write_manifest "$other/steamapps" 4 4 Delta
ln -s "$main/appmanifest_1.acf" "$win/appmanifest_7.acf"
printf 'ARMARC-STEAM-1\n1\t1\tFirst\n2\t2\tSecond\n3\t3\tCharlie\n' > "$work/snapshot.tsv"
printf 'mac\t1\t11\tAlpha\noneclick\t2\t11\tBravo\npc-list\t3\t3\tCharlie\nmac\t4\t11\tDelta\n' > "$work/expected"
"$cli" --import-steam "$work/snapshot.tsv" > "$work/imported"
diff -u "$work/expected" "$work/imported"
"$cli" --import-exe "$PWD/games/skyline/prism.exe"
"$cli" --link-app "$PWD/games/skyline/prism.exe" "$app"
"$cli" --steam-list > "$work/reopened"
diff -u "$work/expected" "$work/reopened"
cp "$support/ArmArc/library.json" "$work/original"
printf 'ARMARC-STEAM-1\n2\t2\tAlpha\t/Other.app\n' > "$work/invalid.tsv"
code=0
"$cli" --import-steam "$work/invalid.tsv" > "$work/rejected" 2>&1 || code=$?
[[ "$code" == 3 ]] || { echo "Invalid import returned $code" >&2; exit 1; }
cmp "$support/ArmArc/library.json" "$work/original"
"$cli" --snapshot "$work/Steam.png" steam
"$cli" --snapshot "$work/Imported.png" imported | grep -Fx route=native
[[ -s "$work/Steam.png" && -s "$work/Imported.png" ]]
printf 'ARMARC-STEAM-1\n' > "$work/empty.tsv"
"$cli" --import-steam "$work/empty.tsv" > "$work/replaced"
grep -v '^pc-list' "$work/expected" > "$work/local"
diff -u "$work/local" "$work/replaced"
printf '%s\n' '{"response":{"game_count":2,"games":[{"appid":1,"name":"Replaced","playtime_forever":3},{"appid":6,"name":"Foxtrot","ignored":"private"}]}}' > "$work/owned.json"
"$cli" --import-steam "$work/owned.json" > "$work/combined"
cp "$work/local" "$work/expected-owned"
printf 'account\t6\t0\tFoxtrot\n' >> "$work/expected-owned"
diff -u "$work/expected-owned" "$work/combined"
! grep -q 'private' "$support/ArmArc/library.json" || exit 1
cp "$support/ArmArc/library.json" "$work/owned-before"
printf '%s\n' '{"response":{"game_count":1,"games":[]}}' > "$work/invalid.json"
code=0
"$cli" --import-steam "$work/invalid.json" > "$work/rejected-json" 2>&1 || code=$?
[[ "$code" == 3 ]]
cmp "$support/ArmArc/library.json" "$work/owned-before"
"$cli" --steam-list > "$work/owned-reopened"
diff -u "$work/expected-owned" "$work/owned-reopened"
# Exercise discovery on disk without starting any third-party software.
cx="$HOME/Applications/CrossOver.app/Contents"
mn="$HOME/Applications/MacNative.app/Contents"
bottle="$support/CrossOver/Bottles/Windows Games"
games="$bottle/drive_c/Program Files (x86)/Steam"
mkdir -p "$cx/SharedSupport/CrossOver/bin" "$games/steamapps" "$mn/MacOS" "$support/MacNative"
printf '<plist/>' > "$cx/Info.plist"
printf '<plist/>' > "$mn/Info.plist"
printf 'fixture' > "$mn/MacOS/MacNative"
printf '#!/bin/sh\nexit 1\n' > "$cx/SharedSupport/CrossOver/bin/cxstart"
chmod +x "$cx/SharedSupport/CrossOver/bin/cxstart"
printf 'fixture' > "$bottle/cxbottle.conf"
printf 'fixture' > "$games/steam.exe"
write_manifest "$games/steamapps" 1 4 Shadow
write_manifest "$games/steamapps" 7 4 Golf
printf '%s\n' '[{"id":"steam:7","source":"steam","externalID":"7","title":"Duplicate","installState":"installed"},{"id":"steam:8","source":"steam","externalID":"8","title":"Hotel","installState":"installed"},{"id":"steam:9","source":"steam","externalID":"9","title":"India","installState":"notInstalled"}]' > "$support/MacNative/library.json"
cp "$work/expected-owned" "$work/client-list"
printf 'crossover\t7\t11\tGolf\nmacnative\t8\t0\tHotel\nmacnative-list\t9\t0\tIndia\n' >> "$work/client-list"
"$cli" --steam-list > "$work/clients"
diff -u "$work/client-list" "$work/clients"
cmp "$support/ArmArc/library.json" "$work/owned-before"
echo "Steam imports, persistence, recovery, CrossOver bottles and MacNative discovery passed."
