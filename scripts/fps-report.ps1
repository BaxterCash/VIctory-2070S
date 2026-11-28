<#
  What a run's log says about its speed: frames a second, where a frame's time
  went (preparing on the CPU against the GPU), and draws dropped for want of a
  pipeline (things missing from the picture while shaders are still being made).

    .\scripts\fps-report.ps1                 the newest play log
    .\scripts\fps-report.ps1 -Log <file>     that log
    .\scripts\fps-report.ps1 -Skip 60        leave out the first 60 samples (loading, menus)

  Reads the periodic "... fps, ... ms/frame (... preparing ...; ... on the GPU ...)" lines.
#>
param(
    [string]$Log,
    [int]$Skip = 0
)
$ErrorActionPreference = 'Stop'

if (-not $Log) {
    $home_ = if ($env:VICTORY_HOME) { $env:VICTORY_HOME } else { Join-Path $env:LOCALAPPDATA 'victory' }
    # (A preload's or a start's that stopped early is a line or two: the newest real run.)
    $newest = Get-ChildItem (Join-Path $home_ 'logs') -Filter '*.log' -ErrorAction SilentlyContinue |
        Where-Object Length -gt 16KB | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $newest) { Write-Host "No log in $home_\logs yet: play once, then run this again."; exit 1 }
    $Log = $newest.FullName
}

$pattern = '(?<fps>\d+(?:\.\d+)?) fps, (?<ms>\d+(?:\.\d+)?) ms/frame \((?<cpu>\d+(?:\.\d+)?) preparing:.*?; (?<gpu>\d+(?:\.\d+)?) on the\s+GPU.*?dropped (?<dropped>\d+(?:\.\d+)?) without a host pipeline \((?<making>\d+) being made\)'
$samples = foreach ($line in [IO.File]::ReadLines($Log)) {
    $m = [regex]::Match($line, $pattern)
    if ($m.Success) {
        [pscustomobject]@{
            Fps     = [double]$m.Groups['fps'].Value
            Ms      = [double]$m.Groups['ms'].Value
            Cpu     = [double]$m.Groups['cpu'].Value
            Gpu     = [double]$m.Groups['gpu'].Value
            Dropped = [double]$m.Groups['dropped'].Value
            Making  = [int]$m.Groups['making'].Value
        }
    }
}
$samples = @($samples | Select-Object -Skip $Skip)

Write-Host "Log: $Log"
$switches = Get-Content $Log -TotalCount 1
if ($switches -match 'VICTORY_FRAMEGEN=1') { Write-Host 'Frame generation: on (frames shown are about twice the rendered ones below)' }
if ($samples.Count -eq 0) { Write-Host 'No frame-rate lines in it yet (they come once the game renders).'; exit 0 }

function Get-Quantile([double[]]$values, [double]$q) {
    $sorted = $values | Sort-Object
    $sorted[[math]::Min($sorted.Count - 1, [math]::Floor($q * ($sorted.Count - 1)))]
}
$fps = [double[]]($samples.Fps)
$fg = if ($switches -match 'VICTORY_FRAMEGEN=1') { 2 } else { 1 }
'{0} samples' -f $samples.Count
'rendered fps: median {0:N1}, worst 10% {1:N1}, best {2:N1}' -f (Get-Quantile $fps 0.5), (Get-Quantile $fps 0.1), ($fps | Measure-Object -Maximum).Maximum
if ($fg -gt 1) { 'shown fps (x{0}): median {1:N1}, worst 10% {2:N1}' -f $fg, ((Get-Quantile $fps 0.5) * $fg), ((Get-Quantile $fps 0.1) * $fg) }
'a frame: median {0:N1} ms, of it {1:N1} ms preparing on the CPU and {2:N1} ms on the GPU' -f (Get-Quantile ([double[]]$samples.Ms) 0.5), (Get-Quantile ([double[]]$samples.Cpu) 0.5), (Get-Quantile ([double[]]$samples.Gpu) 0.5)
$cpu = Get-Quantile ([double[]]$samples.Cpu) 0.5; $gpu = Get-Quantile ([double[]]$samples.Gpu) 0.5
if ($cpu -gt $gpu * 1.3) { '=> the CPU side sets the frame rate (the layer preparing lists), not the graphics card' }
elseif ($gpu -gt $cpu * 1.3) { '=> the graphics card sets the frame rate' }
$dropping = @($samples | Where-Object Dropped -gt 0)
'draws dropped for want of a pipeline: in {0} of {1} samples, at most {2:N0} a frame' -f $dropping.Count, $samples.Count, ($samples.Dropped | Measure-Object -Maximum).Maximum
if ($dropping.Count -gt 0) { '=> shaders were still being made while playing: run Preload-Tuned.cmd once (beside victory-tuned.exe)' }
$pins = Select-String -Path $Log -Pattern "the title's thread pins" | Select-Object -First 1
if ($pins) { "title thread placement: $($pins.Line -replace '^.*?chosen=(\w+).*$', '$1')" }
