# Run from a standard Windows user account. Keep saves under the temporary test directory.
param([switch]$Graphics)
$ErrorActionPreference = 'Stop'
$principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Use a non-elevated PowerShell window.'
}
$out = Join-Path ([IO.Path]::GetTempPath()) ('armarc-world-' + [Guid]::NewGuid().ToString('N'))
$game = Join-Path $out 'openttd-16.0-windows-win64'
New-Item -ItemType Directory -Path $out | Out-Null
Write-Output "Evidence in $out"

function Get-WorldArchive($file, $relative, $digest, $dest) {
    $zip = Join-Path $out $file
    Invoke-WebRequest -UseBasicParsing -Uri "https://cdn.openttd.org/$relative" -OutFile $zip -TimeoutSec 120
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash -ne $digest) { throw "Bad archive checksum $file" }
    Expand-Archive -LiteralPath $zip -DestinationPath $dest
}
Get-WorldArchive 'game.zip' 'openttd-releases/16.0/openttd-16.0-windows-win64.zip' 'db4a41bb5f5c4fa331a4fa0fd3a35222d3c61465351955c67001d701b435038a' $out
Get-WorldArchive 'gfx.zip' 'opengfx-releases/8.0/opengfx-8.0-all.zip' '43a0c1dabf39cb865394f3a6cc36d4da5c10ecfaaf55652043104806810903be' (Join-Path $game 'baseset')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'openttd.cfg') -Destination $game

function Invoke-WorldTrial($name, $ticks, $options) {
    $output = Join-Path $game 'save\autosave\exit.sav'
    if (Test-Path -LiteralPath $output) { throw 'Unexpected prior save' }
    $exe = Join-Path $game 'openttd.exe'
    $arguments = "-c openttd.cfg -X -x -m null -s null -v null:ticks=$ticks $options"
    $p = Start-Process -FilePath $exe -WorkingDirectory $game -ArgumentList $arguments -PassThru
    if (-not $p.WaitForExit(120000)) { $p.Kill(); throw "Timed out $name" }
    if ($p.ExitCode -ne 0) { throw "OpenTTD failed $name" }
    $save = Join-Path $game "$name.sav"
    Move-Item -LiteralPath $output -Destination $save
    $data = [IO.File]::ReadAllBytes($save)
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $tiles = [BitConverter]::ToString($sha.ComputeHash($data, 550, 786543)).Replace('-', '').ToLowerInvariant() }
    finally { $sha.Dispose() }
    $clock = [BitConverter]::ToString($data, 787428, 14)
    $id = [Text.Encoding]::ASCII.GetString($data, 787472, 32)
    if ($name -eq 'first') { $script:firstId = $id }
    Write-Output "$name clock=$clock same_world=$($id -eq $script:firstId) map=$tiles"
}
if ($Graphics) {
    Invoke-WorldTrial 'visual' 8840 '-t 1950 -G 1 -g'
    $cfg = [IO.File]::ReadAllText((Join-Path $game 'openttd.cfg'))
    $cfg = $cfg.Replace('autosave_on_exit = true', 'autosave_on_exit = false').TrimEnd()
    [IO.File]::WriteAllText((Join-Path $game 'visual.cfg'), $cfg + "`nscreenshot_format = bmp`nprefer_sprite_font = true`ngui_scale = 100`nlanguage = `"english_US.lng`"`n", [Text.Encoding]::ASCII)
    $start = @('screenshot viewport armarc-screen', 'screenshot normal size 1280 960 armarc-map',
        'schedule on-next-calendar-month scripts/stop.scr')
    Set-Content -LiteralPath (Join-Path $game 'scripts\game_start.scr') -Value $start -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $game 'scripts\stop.scr') -Value 'exit' -Encoding ASCII
    $argsVisual = '-c visual.cfg -X -x -m null -s null -v win32:no_threads -b 32bpp-anim -r 1280x960 -g visual.sav'
    $p = Start-Process -FilePath (Join-Path $game 'openttd.exe') -WorkingDirectory $game -ArgumentList $argsVisual -PassThru
    if (-not $p.WaitForExit(45000)) { $p.Kill(); throw 'Timed out rendering' }
    if ($p.ExitCode -ne 0) { throw 'OpenTTD failed graphics run' }
    foreach ($name in 'armarc-screen.bmp','armarc-map.bmp') {
        $path = Join-Path $game "screenshot\$name"
        $bmp = [IO.File]::ReadAllBytes($path)
        if ($bmp.Length -ne 3686454 -or [BitConverter]::ToUInt16($bmp,0) -ne 0x4D42 -or
            [BitConverter]::ToInt32($bmp,18) -ne 1280 -or [BitConverter]::ToInt32($bmp,22) -ne 960 -or
            [BitConverter]::ToUInt16($bmp,28) -ne 24 -or [BitConverter]::ToInt32($bmp,30) -ne 0) {
            throw "Unexpected image format $name"
        }
        $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
        Write-Output "$name $hash"
        if ((Get-Content -LiteralPath (Join-Path $PSScriptRoot 'frames.sha256')) -cnotcontains "$hash  $name") {
            throw "Unexpected pixels $name"
        }
    }
    return
}
Invoke-WorldTrial 'first' 7500 '-t 1950 -G 1201234 -g'
Invoke-WorldTrial 'resumed' 500 '-g first.sav'
Invoke-WorldTrial 'repeat1' 500 '-g first.sav'
Invoke-WorldTrial 'control' 8000 '-t 1950 -G 1201234 -g'
Invoke-WorldTrial 'repeat2' 8000 '-t 1950 -G 1201234 -g'
