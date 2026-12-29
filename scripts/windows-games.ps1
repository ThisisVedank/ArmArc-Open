# Run from a Windows x64 checkout. Add -Graphics only when a D3D9 HAL is available.
param([switch]$Graphics)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$prism = 'games/skyline/prism.exe'
$aster = 'games/aster/aster.exe'
$oracle = 'games/d3d9-oracle/oracle.exe'
$pinned = @{
    $prism  = '9e3fdec5d7095b9497887e53be3ca3a0911049b191b84165ea474cd9bb3d1135'
    $aster  = '88516a99c94ef0911f12eb9e858f9e68b72afbd9c22ffea722b9ca748bf21136'
    $oracle = 'c54a794d0c9353ce825741307df0e89049c0af8575b455c185aa5f1ce3a5a98e'
}

function Invoke-GameOracle([string]$File, [string]$Mode, [string]$Expected) {
    if (-not $pinned.ContainsKey($File)) { throw "Unknown guest $File" }
    $path = Join-Path $root $File
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $pinned[$File]) {
        throw "SHA-256 mismatch for $File. Refusing to launch."
    }

    $name = "$File $Mode".Trim()
    $start = [System.Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $path
    $start.WorkingDirectory = Split-Path -Parent $path
    $start.Arguments = $Mode
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $raw = [System.IO.MemoryStream]::new()
    $child = [System.Diagnostics.Process]::Start($start)
    try {
        # Drain the raw pipes before waiting. Prism's 360 KB frame exceeds pipe capacity.
        $copy = $child.StandardOutput.BaseStream.CopyToAsync($raw)
        $errors = $child.StandardError.ReadToEndAsync()
        if (-not $child.WaitForExit(20000)) {
            $child.Kill()
            throw "Timeout after 20 seconds for $name"
        }
        if (-not $copy.Wait(3000) -or -not $errors.Wait(3000)) {
            throw "Output timeout for $name"
        }
        if ($child.ExitCode -ne 0 -or $errors.Result.Length -ne 0) {
            throw "$name returned $($child.ExitCode). $($errors.Result)"
        }
        $bytes = $raw.ToArray()
    } finally {
        $child.Dispose()
        $raw.Dispose()
    }

    if ($Mode -eq '--pixels') {
        $sha = [System.Security.Cryptography.SHA256]::Create()
        try {
            $digest = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '').ToLowerInvariant()
        } finally {
            $sha.Dispose()
        }
        if ($bytes.Length -ne 360000 -or $digest -cne $Expected) {
            throw "$name returned $($bytes.Length) bytes, SHA-256 $digest"
        }
        Write-Output "PASS $name 360000 bytes SHA-256 $digest"
        return
    }

    $actual = [System.Text.Encoding]::ASCII.GetString($bytes)
    if ($File -eq $oracle) {
        # Driver rounding can vary. Preserve the actual four rows for cross-device comparison.
        if ($actual -cnotmatch '\A(?:[0-9a-f]{8}(?: [0-9a-f]{8}){5}\n){4}\z') {
            throw "$name returned invalid D3D9 pixel rows"
        }
        Write-Output "PASS $name 24 pixel samples"
        Write-Output ($actual.TrimEnd([char]10))
    } else {
        $wanted = [System.Text.Encoding]::ASCII.GetBytes($Expected)
        if ([Convert]::ToBase64String($bytes) -cne [Convert]::ToBase64String($wanted)) {
            throw "$name returned unexpected bytes ($($bytes.Length))"
        }
        Write-Output "PASS $name $($actual.Trim().Replace([char]10, [char]32))"
    }
}

# Match the LF-terminated guest references even when the script is copied on its own.
Invoke-GameOracle $prism '--quick' "9c3442bc`n"
Invoke-GameOracle $prism '--verify' "9c3442bc`n78fca687`nf7cbb476`n06df4996`n"
Invoke-GameOracle $prism '--pixels' '807fa1a2bcf46682338a08f3fbee113766aa0652c89075984a50a5beae4fb04a'
Invoke-GameOracle $aster '--title' "ASTER cf86c3ad`n"
Invoke-GameOracle $aster '--logic' "ASTER a8c51f2f`n"
if ($Graphics) {
    Invoke-GameOracle $aster '--quick' "ASTER cf86c3ad`n"
    Invoke-GameOracle $aster '--verify' "ASTER a8c51f2f`n"
    Invoke-GameOracle $oracle '' ''
}
