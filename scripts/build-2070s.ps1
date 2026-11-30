# Build a cache-compatible Zen/Zen+ executable. Never install or run it here.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$baseline = '5149321fd74cb5cbc690a26b11c0a1b03116dd1c'
$target = 'x86_64-pc-windows-msvc'
function Check-Native { param([string]$Step) if ($LASTEXITCODE -ne 0) { throw "$Step failed ($LASTEXITCODE)" } }
Push-Location $root
$oldFlags = $env:RUSTFLAGS
$oldEncoded = $env:CARGO_ENCODED_RUSTFLAGS
try {
    & git merge-base --is-ancestor $baseline HEAD
    Check-Native 'Cache baseline ancestry'
    $changes = @(& git diff --name-only $baseline --)
    Check-Native 'Cache baseline diff'
    # Only diagnostics and project tooling may differ in this first build.
    $allowed = @('apps/victory/src/main.rs','apps/victory/src/play.rs','apps/victory/src/warm.rs',
        'scripts/build-2070s.ps1','scripts/install-2070s.ps1','docs/2070s-cache.md',
        'scripts/review-2070s-upstream.ps1','.github/workflows/build-2070s.yml')
    $unexpected = @($changes | Where-Object { $_ -notin $allowed })
    if ($unexpected.Count) { throw "Source differs from release baseline: $($unexpected -join ', '). Review before changing cache compatibility." }
    $dirty = @(& git status --porcelain --untracked-files=normal)
    Check-Native 'Clean checkout check'
    if ($dirty.Count) { throw 'Use a clean committed checkout for reproducibility.' }
    Remove-Item Env:CARGO_ENCODED_RUSTFLAGS -ErrorAction SilentlyContinue
    $env:RUSTFLAGS = '-C target-cpu=znver1'
    & cargo build --locked --profile native --target $target -p victory --target-dir (Join-Path $root 'target')
    Check-Native 'Windows release build'
    $exe = Join-Path $root "target\$target\native\victory.exe"
    if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw "Missing executable: $exe" }
    $commit = (& git rev-parse HEAD).Trim()
    Check-Native 'Commit identity'
    $hash = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant()
    $manifest = [ordered]@{ source_commit = $commit; cache_baseline = $baseline; cpu = 'znver1'; target = $target; profile = 'native'; sha256 = $hash }
    $manifest | ConvertTo-Json | Set-Content -LiteralPath (Join-Path (Split-Path $exe -Parent) 'victory-2070s-build.json') -Encoding UTF8
    Write-Host "Built $exe"
    Write-Host "SHA256 $hash"
} finally {
    $env:RUSTFLAGS = $oldFlags
    $env:CARGO_ENCODED_RUSTFLAGS = $oldEncoded
    Pop-Location
}
