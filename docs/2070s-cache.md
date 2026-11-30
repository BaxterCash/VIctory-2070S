# VIctory-2070S: cache-compatible first build

This branch is based on upstream release v2026.11.28.1 (commit
`5149321fd74cb5cbc690a26b11c0a1b03116dd1c`), not the newer main branch.
The upstream release asset digest is recorded in the installer. The default
branch has newer shader translator changes; they are deliberately not included
in this build.

## Build

Windows x64, Rust toolchain pinned in rust-toolchain.toml and Visual Studio
C++ Build Tools with the Windows SDK are required. Clone this branch and
run in PowerShell:

    .\scripts\build-2070s.ps1

The existing native profile uses fat LTO and one codegen unit. The script
sets LLVM target-cpu=znver1 (Zen/Zen+), appropriate for Ryzen 2700X, rather
than tuning for the build machine. It builds only, never installs or starts
the runtime. The shader translator, shader cache, dependencies and graphics
pipeline construction are unchanged. The only Rust edits expose a strict
status query and report the existing fingerprint. This is CPU-side tuning,
not a measured GPU performance improvement.

## Install without losing preload work

Wait for the existing preload to finish and exit all Victory processes.
Record the 16-character fingerprint in the original preload log. Keep the
same GPU, driver, settings, working directory, cache configuration and full
path of the original executable. From the original working directory:

    & 'PATH-TO-REPO\scripts\install-2070s.ps1' -ExistingExe 'PATH-TO-EXISTING\victory.exe' -ExpectedFingerprint 'YOUR-16-HEX-FINGERPRINT'

If the original launcher used explicit play flags, pass the same flags via
-PlayArgs. The script checks the old executable digest and the candidate
build manifest, swaps at the identical executable path with a backup, and
runs play --preload-check. It requires the same fingerprint, existing
translated shaders, nonzero completed pipelines and zero remaining work.
Otherwise it rolls back automatically. The status check may initialize
D3D12 and write a normal diagnostic log; it does not launch the game or
compile the preload. Do not run it while the old preload is active.

No cache files are copied into git, deleted, or relabeled. The default cache
is %LOCALAPPDATA%\victory\cache unless an existing configuration overrides it.
The driver may independently invalidate its private cache even when the
runtime's status markers match. Cache compatibility is not a guarantee of
zero driver work or better FPS. Keep backups and do not override validity
checks when updating the translator or graphics state.

## Future changes

Run scripts/review-2070s-upstream.ps1 for a read-only upstream review.
The branch deliberately avoids auto-merges. Keep cache-neutral CPU changes
separate from shader/pipeline changes. Review and test every upstream patch
before promoting it, compare warm fingerprints with the same settings,
and allow a genuine new cache when the shader translator, GPU driver or
graphics pipeline requirements change. Never mark uncompiled entries done.
