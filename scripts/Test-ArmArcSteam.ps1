# Run next to Export-ArmArcSteam.ps1 with Windows PowerShell 5.1 or later.
[CmdletBinding()]
param([switch]$RequireInstalled)

$ErrorActionPreference = 'Stop'
$exporter = Join-Path $PSScriptRoot 'Export-ArmArcSteam.ps1'
$utf8 = [Text.UTF8Encoding]::new($false, $true)
$temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$run = Join-Path $temp ('ArmArc-' + [guid]::NewGuid().ToString('N'))
$main = "$run\Primary"
$extra = "$run\Extra [Library]"
$old = "$run\Legacy"
$probe = "$run\Checks"
$header = "ARMARC-STEAM-1`n"

function Write-Fixture($path, $data) {
    [IO.File]::WriteAllText($path, $data, $utf8)
}
function Write-App($root, $id, $name, $build = '9', $fields = '"StateFlags" "4" "SizeOnDisk" "100"') {
    $vdf = '"AppState" {{ "appid" "{0}" "name" "{1}" "buildid" "{2}" {3} }}'
    Write-Fixture "$root\steamapps\appmanifest_$id.acf" ($vdf -f $id,$name,$build,$fields)
}
$failed = @()
function Test-Export($root, $label, $rows = '', [switch]$Observe) {
    $out = "$run\$label.tsv"
    & $exporter -SteamRoot $root -OutputPath $out | Out-Null
    $bytes = [IO.File]::ReadAllBytes($out)
    $expected = $utf8.GetBytes($header + $rows)
    if ([Convert]::ToBase64String($bytes) -cne [Convert]::ToBase64String($expected)) {
        if ($Observe) { "OBSERVED $label" }
        else { $script:failed += $label; "FAIL $label" }
        return $utf8.GetString($bytes)
    }
    "PASS $label ($($bytes.Length) bytes)"
}

try {
    foreach ($root in $main,$extra,$old,$probe) {
        [void][IO.Directory]::CreateDirectory("$root\steamapps")
    }
    Test-Export $probe 'empty'
    $list = '"libraryfolders" {{ "0" {{ "path" "{0}" }} // comment
        "1" {{ "path" "{1}" "apps" {{ "123" "500" }} }} "2" "{2}" "3" "{2}\\Offline" }}'
    $paths = @($main,$extra,$old | ForEach-Object { $_.Replace('\','\\') })
    Write-Fixture "$main\steamapps\libraryfolders.vdf" ([char]0xfeff + ($list -f $paths))
    $cat = [char]0x732b
    $meta = '"StateFlags" "6" "SizeOnDisk" "100" "LastOwner" "76560000000000000" "LauncherPath" "C:\\Private" "Nested" { "name" "Private" }'
    Write-App $main 2 ($cat + ' \"Fun\"') 100 $meta
    Write-App $extra 2 'Duplicate' 200
    Write-App $extra 123 'Second' 333
    Write-App $old 10 'Legacy' 400
    Write-App $main '4294967295' 'Max' '18446744073709551615'
    $rows = "2`t100`t$cat `"Fun`"`n10`t400`tLegacy`n123`t333`tSecond`n4294967295`t18446744073709551615`tMax`n"
    Test-Export $main 'libraries' $rows

    foreach ($id in '0','04','-8','4294967296','228980','365670') { Write-App $main $id 'Skip' }
    $i = 30
    foreach ($build in '-1','05','1.2','1e5','','1 ','18446744073709551616') {
        Write-App $main ($i++) 'Bad build' $build
    }
    foreach ($flags in '0','2','oops','4294967296') {
        Write-App $main ($i++) 'Bad flags' 9 ('"SizeOnDisk" "100" "StateFlags" "' + $flags + '"')
    }
    foreach ($title in '', ' ', "a`tb","a`nb","a`rb","a$([char]0x2028)b",'a\tb',
        'C:\\Users\\Private','D:/Private','\\\\server\\share',('a' * 513), ([string]$cat * 171), "a$([char]0x202e)b", 'Owner 76560000000000000','STEAM_0:0:123') {
        Write-App $main ($i++) $title
    }
    Write-App $main 70 'Duplicate key' 9 '"StateFlags" "4" "SizeOnDisk" "100" "Name" "Other"'
    $apps = "$main\steamapps"
    $good = '"AppState" { "appid" "71" "name" "Wrong file" "buildid" "9" "StateFlags" "4" "SizeOnDisk" "100" }'
    Write-Fixture "$apps\appmanifest_72.acf" $good
    Write-Fixture "$apps\appmanifest_71.acf" $good.TrimEnd('}')
    Write-Fixture "$apps\appmanifest_73.acf" '"AppState" { "appid" "73" "name" "Unclosed'
    Write-Fixture "$apps\appmanifest_74.acf" '"AppState" { "appid" "74" "name" "Nested" "StateFlags" "4" "SizeOnDisk" "100" "depots" { "buildid" "9" } }'
    [IO.File]::WriteAllBytes("$apps\appmanifest_75.acf", [byte[]](255,255))
    Write-Fixture "$apps\appmanifest_76.acf" ''
    Test-Export $main 'filtered' $rows

    Write-App $probe 86 'Installed' 9 '"StateFlags" "4" "SizeOnDisk" "100"'
    Test-Export $probe 'control' "86`t9`tInstalled`n"
    Write-App $probe 80 'Missing flags' 9 '"SizeOnDisk" "100"'
    Write-App $probe 81 'Missing size' 9 '"StateFlags" "4"'
    $i = 82
    foreach ($size in '0','-1','invalid','18446744073709551616') {
        Write-App $probe ($i++) "Size $size" 9 ('"StateFlags" "4" "SizeOnDisk" "' + $size + '"')
    }
    Test-Export $probe 'installed' "86`t9`tInstalled`n" -Observe:(-not $RequireInstalled)

    Write-App $old 90 'profile_76560000000000000'
    Write-App $old 91 'Owner [U:1:12345]'
    Write-App $old 92 '//server/share/private'
    Test-Export $main 'privacy' $rows
    if ($failed.Count) { throw "Failed tests: $($failed -join ', ')" }
} finally {
    if ([IO.Path]::GetDirectoryName($run) -eq $temp.TrimEnd('\') -and
        [IO.Path]::GetFileName($run) -match '^ArmArc-[0-9a-f]{32}$' -and [IO.Directory]::Exists($run)) {
        Remove-Item -LiteralPath $run -Recurse -Force
    }
}
