# Fetch metadata only; no merging, execution, or automatic cache invalidation.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$repos = @('zexulz/zexulz-port', 'OGShotz/VIctory-Turing')
Push-Location $root
try {
    foreach ($repo in $repos) {
        Write-Host "=== $repo ==="
        & git fetch --no-tags "https://github.com/$repo.git" HEAD
        if ($LASTEXITCODE -ne 0) { Write-Warning "Could not fetch $repo"; continue }
        & git log --max-count=15 --oneline HEAD..FETCH_HEAD
        & git diff --stat HEAD...FETCH_HEAD
        if ($LASTEXITCODE -ne 0) { Write-Warning "No usable common history for $repo" }
    }
} finally { Pop-Location }
