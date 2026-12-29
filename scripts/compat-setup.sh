#!/bin/bash
# Optional WineHQ development build. Keep third-party files out of the app and git.
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/setup.sh
mkdir -p bin
(cd compat && ../.tools/blood build --release -o ../bin/armarc-compat)

# A caller supplying Wine controls its installation. Do not download another one.
if [[ -n ${ARMARC_WINE+x} ]]; then
    ./bin/armarc-compat status
    exit
fi

if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
    echo "The pinned x86_64 Wine loader requires Rosetta. No system software was installed." >&2
    exit 1
fi
umask 077
version=11.23
archive="wine-devel-$version-macos-x64.tar.xz"
url="https://github.com/Gcenx/macOS_Wine_builds/releases/download/$version/$archive"
digest=65b8b5c9a3efce2c9048e3f1210d2e16800266fd641b4ed608a74332fad23a40
base="$PWD/.tools/compat"
dest="$base/$version"
relative="Wine Devel.app/Contents/Resources/wine/bin"

# The upstream CLI binaries have ad-hoc signatures, not Developer ID signatures.
# Check the pinned release digest before extraction, then verify both loaders.
verify_tools() {
    local dir="$1/$relative"
    [[ -d "$dir" && -x "$dir/wine" && -x "$dir/wineserver" && ! -L "$dir/wine" && ! -L "$dir/wineserver" ]] ||
        { echo "Missing Wine $version tools in $dir" >&2; exit 1; }
    (
        cd "$dir"
        /usr/bin/shasum -a 256 -c - <<'SHA'
30b22949b5a438805e3dc80c196fabdfb6cf3e107671de71cc2924292d67b107  wine
234eb916f74ad453f50aa688120123d4ddd190b0120b5514ddf6d848ec6716a1  wineserver
SHA
        /usr/bin/codesign --verify --strict wine
        /usr/bin/codesign --verify --strict wineserver
    )
}

[[ ! -L "$base" && ! -L "$dest" ]] || { echo "Refusing a linked engine directory." >&2; exit 1; }
mkdir -p "$base"
if [[ ! -e "$dest" ]]; then
    # Archive, expanded files, one fresh prefix and working space.
    available=$(df -k "$base" | awk 'END {print $4}')
    [[ $available =~ ^[0-9]+$ && $available -ge 2097152 ]] ||
        { echo "Wine setup requires at least 2 GiB free." >&2; exit 1; }
    lock="$base/.install-$version"
    mkdir "$lock" || { echo "Setup is already active or was interrupted. Inspect $lock." >&2; exit 1; }
    stage=$(mktemp -d "$base/.stage-XXXXXXXX")
    trap 'rm -rf "$stage"; rmdir "$lock"' EXIT
    echo "Fetching Wine $version from the WineHQ macOS package maintainer."
    source="$base/$archive"
    if [[ ! -f "$source" || -L "$source" ]]; then
        source="$stage/$archive"
        /usr/bin/curl -fLsS --proto '=https' --proto-redir '=https' --max-filesize 225802776 \
            --retry 2 --max-time 900 -o "$source" "$url"
    fi
    [[ $(/usr/bin/shasum -a 256 "$source" | cut -d' ' -f1) = "$digest" ]] ||
        { echo "Release SHA-256 mismatch. Nothing was extracted." >&2; exit 1; }
    mkdir "$stage/$version"
    /usr/bin/tar -xJf "$source" -C "$stage/$version"
    verify_tools "$stage/$version"
    [[ ! -e "$dest" && ! -L "$dest" ]] || { echo "Destination appeared during setup." >&2; exit 1; }
    mv "$stage/$version" "$dest"
else
    verify_tools "$dest"
fi
echo "This is an optional command-line Wine build. Its app wrapper has no Developer ID signature."
./bin/armarc-compat status
