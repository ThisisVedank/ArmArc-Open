param(
    [string]$SteamRoot,
    [string]$OutputPath = "$HOME\armarc-steam.tsv"
)
$ErrorActionPreference = 'Stop'
$utf8 = [Text.UTF8Encoding]::new($false, $true)

function Read-Block($tokens, $depth) {
    if ($depth -gt 32) { throw 'VDF nesting too deep' }
    $map = @{}
    while ($tokens.MoveNext()) {
        $key = $tokens.Current.Value
        if ($key -eq '}' -and $depth) { return $map }
        if ($key[0] -ne '"' -or !$tokens.MoveNext()) { throw 'Invalid key' }
        $key = $key.Trim('"')
        if ($map.ContainsKey($key)) { throw 'Duplicate key' }
        $v = $tokens.Current.Value
        if ($v -eq '{') { $map[$key] = Read-Block $tokens ($depth + 1) }
        elseif ($v[0] -eq '"') {
            $map[$key] = $v.Substring(1, $v.Length - 2) -replace '\\(["\\])', '$1'
        } else { throw 'Invalid value' }
    }
    if ($depth) { throw 'Missing brace' }
    return $map
}

function Read-Vdf($file) {
    $max = if ($file -like '*libraryfolders.vdf') { 1MB } else { 128KB }
    if ([IO.FileInfo]::new($file).Length -gt $max) { throw 'Steam metadata exceeds the supported size' }
    $s = $utf8.GetString([IO.File]::ReadAllBytes($file)).TrimStart([char]0xfeff)
    $parts = [regex]::Matches($s, '"(?:[^"\\]|\\.)*"|//[^\r\n]*|[^\s]')
    $tokens = @($parts | Where-Object { !$_.Value.StartsWith('//') })
    if ($tokens.Value -contains '"') { throw 'Unclosed quote' }
    Read-Block ($tokens.GetEnumerator()) 0
}

if (!$SteamRoot) { $SteamRoot = (Get-ItemProperty 'HKCU:\Software\Valve\Steam').SteamPath }
$local = [IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -in 'Fixed','Removable','Ram' }
if ($SteamRoot -notmatch '^[a-z]:[\\/]' -or [IO.Path]::GetPathRoot($SteamRoot) -notin $local.Name -or
    ![IO.Directory]::Exists("$SteamRoot\steamapps")) { throw 'Steam not found' }
$roots = @($SteamRoot)
$list = "$SteamRoot\steamapps\libraryfolders.vdf"
if ([IO.File]::Exists($list)) {
    $folders = (Read-Vdf $list).libraryfolders
    foreach ($entry in $folders.GetEnumerator()) {
        if ($entry.Key -notmatch '^[0-9]+$') { continue }
        $path = $entry.Value
        if ($path -is [hashtable]) { $path = $path.path }
        if ($path -is [string] -and $path -match '^[a-z]:[\\/]') { $roots += $path }
    }
}

# Steamworks Common Redistributables and Blender have app manifests too.
$nonGames = 228980, 365670
$games = @{}
foreach ($root in ($roots | Select-Object -Unique)) {
    if ([IO.Path]::GetPathRoot($root) -notin $local.Name) { continue }
    $files = Get-ChildItem -LiteralPath "$root\steamapps" -File -Filter 'appmanifest_*.acf' -ErrorAction SilentlyContinue
    foreach ($file in $files) {
        try {
            $app = (Read-Vdf $file.FullName).AppState
            $id, $build, $title = $app.appid, $app.buildid, $app.name
            if ($id -notmatch '\A[1-9][0-9]{0,9}\z' -or [uint32]$id -in $nonGames) { continue }
            if ($file.Name -ne "appmanifest_$id.acf" -or $games.ContainsKey($id)) { continue }
            if ($build -notmatch '\A(0|[1-9][0-9]{0,19})\z' -or ![uint64]::TryParse($build, [ref]$null)) { continue }
            if ($app.StateFlags -notmatch '\A[0-9]+\z' -or !([uint32]$app.StateFlags -band 4)) { continue }
            if ($app.SizeOnDisk -notmatch '\A[1-9][0-9]{0,19}\z' -or ![uint64]::TryParse($app.SizeOnDisk, [ref]$null)) { continue }
            if ($title -isnot [string] -or !$title.Trim() -or $title -cmatch '[\p{Cc}\p{Zl}\p{Zp}]|\\[trn]') { continue }
            if ($title -match '[A-Za-z]:[\\/]|\\\\|(?<![0-9])7656[0-9]{13}(?![0-9])|\[U:[0-9]+:[0-9]+\]|(?:^|\s)//[^/\s]+/|\bSTEAM_[0-9]:[01]:[0-9]+') { continue }
            if ($utf8.GetByteCount($title) -gt 512 -or $title -match '[\u202a-\u202e\u2066-\u2069\ufeff]') { continue }
            $games[$id] = "$id`t$build`t$title"
        } catch { continue }
    }
}
if ($games.Count -gt 3000) { throw 'Steam list exceeds 3,000 entries. Previous output left unchanged.' }
$rows = @('ARMARC-STEAM-1') + @($games.Keys | Sort-Object { [uint32]$_ } | ForEach-Object { $games[$_] })
[IO.File]::WriteAllText($OutputPath, ($rows -join "`n") + "`n", $utf8)
