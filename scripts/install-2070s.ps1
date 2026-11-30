# Run only after the original preload has finished and all Victory processes exit.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ExistingExe,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-fA-F]{16}$')][string]$ExpectedFingerprint,
    [string]$CandidateExe = (Join-Path (Split-Path $PSScriptRoot -Parent) 'target\x86_64-pc-windows-msvc\native\victory.exe'),
    [string[]]$PlayArgs = @()
)
$ErrorActionPreference = 'Stop'
$ExistingExe = (Resolve-Path -LiteralPath $ExistingExe).ProviderPath
$CandidateExe = (Resolve-Path -LiteralPath $CandidateExe).ProviderPath
if ($ExistingExe -eq $CandidateExe) { throw 'Candidate and installed executable must be different files.' }
$originalHash = '9a78c1fa77cc95aa2feb7e3cf6158bb2598924c828ff223e06a969a460daff2f'
if ((Get-FileHash -LiteralPath $ExistingExe -Algorithm SHA256).Hash -ne $originalHash) { throw 'Installed EXE does not match the supported v2026.11.28.1 release.' }
$manifestPath = Join-Path (Split-Path $CandidateExe -Parent) 'victory-2070s-build.json'
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
if ($manifest.cache_baseline -ne '5149321fd74cb5cbc690a26b11c0a1b03116dd1c' -or
    $manifest.cpu -ne 'znver1' -or
    (Get-FileHash -LiteralPath $CandidateExe -Algorithm SHA256).Hash -ne $manifest.sha256) {
    throw 'Candidate does not match its cache-compatible build manifest.'
}
if (@(Get-Process | Where-Object { $_.ProcessName -like 'victory*' }).Count) { throw 'Exit all Victory processes first. Do not interrupt a running preload.' }
# The driver's cache and the warm fingerprint depend on the full executable path.
# Stage on the same volume. Never rename the active executable for normal use.
$id = [Guid]::NewGuid().ToString('N')
$stage = "$ExistingExe.$id.stage"
$backup = "$ExistingExe.$id.backup"
$failed = "$ExistingExe.$id.rejected"
$installed = $false
$accepted = $false
try {
    Copy-Item -LiteralPath $CandidateExe -Destination $stage
    if ((Get-FileHash -LiteralPath $stage -Algorithm SHA256).Hash -ne $manifest.sha256) { throw 'Staged executable hash mismatch.' }
    [IO.File]::Replace($stage, $ExistingExe, $backup)
    $installed = $true
    # Run from the same working directory and with the same play options as the
    # original launch. Settings/cache/adapter/driver must not have changed.
    # This invokes status only: no game launch or preload.
    $output = @(& $ExistingExe play @PlayArgs --preload-check 2>&1 | ForEach-Object { "$_" })
    $exit = $LASTEXITCODE
    $output | Write-Host
    $line = @($output | Where-Object { $_ -match '^status ' })
    if ($exit -ne 0 -or $line.Count -ne 1) { throw 'Could not verify pipeline cache status.' }
    $m = [regex]::Match($line[0], '^status known=(\d+) done=(\d+) bad=(\d+) none=(\d+) left=(\d+) early_left=(\d+) shaders=([01]) fingerprint=([0-9a-f]{16})$')
    if (-not $m.Success -or $m.Groups[8].Value -ne $ExpectedFingerprint -or
        [long]$m.Groups[1].Value -le 0 -or [long]$m.Groups[2].Value -le 0 -or
        $m.Groups[7].Value -ne '1' -or [long]$m.Groups[5].Value -ne 0) {
        throw 'Expected warm fingerprint or completed cache not found. No forced reuse or preload bypass.'
    }
    $accepted = $true
    Write-Host "Cache verified: fingerprint $ExpectedFingerprint; $($m.Groups[2].Value) pipelines marked done."
    Write-Host "Original executable backup: $backup"
} finally {
    if ($installed -and -not $accepted) {
        [IO.File]::Replace($backup, $ExistingExe, $failed)
        Write-Warning "Restored original executable. Rejected candidate saved at $failed"
    }
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage }
}
