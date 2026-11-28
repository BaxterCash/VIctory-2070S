# zexulz-port

**VIctory on an 8 GB GeForce RTX 4060 and an Intel hybrid CPU, on Windows 10.**

A fork of [trustno1-coder/VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA),
itself a fork of [VIctory](https://github.com/Marvisak/VIctory): a compatibility layer
that runs an Xbox Series title natively on Windows from files **you** supply. This fork
is tuned for a PC that the upstream projects were not built on: a GeForce RTX 4060 with
8 GB, an Intel Core i5-14400F (6 fast P-cores, 4 slow E-cores), 32 GB of RAM, Windows 10.

> **This repository contains no game files, code or assets**, and never will. You need
> your own legally obtained copy of the title. It is not affiliated with or endorsed by
> the title's developer or publisher, nor by NVIDIA. See
> [docs/asset-policy.md](docs/asset-policy.md); `cargo xtask policy` checks every file.

> **Reporting a problem?** Please attach **both** logs from the run that went wrong.
> Paste `%LOCALAPPDATA%` into the address bar of File Explorer to get there.
>
> 1. **The play log**, in `%LOCALAPPDATA%\victory\logs\`: the newest
>    `victory-nvidia-play-<date>-<time>-<number>.log`. The window shows its path at the
>    start, on the line `Log: ...`.
> 2. **The crash log**: `%LOCALAPPDATA%\VIctory\data\7952987A\crashes.log`, and, if
>    there is one from that run, the newest `victory-<date>-<time>-<number>.crash.log` in
>    `%LOCALAPPDATA%\VIctory\data\7952987A\temp\`.
>
> Also say which GPU and CPU, Windows version (10 or 11) and release you used.

## What it does

The title is an Xbox Series build. VIctory loads its executable on a PC, answers the
console's system calls itself, and translates its graphics work, console GPU shaders
included, into Direct3D 12. VIctory-NVIDIA added DLSS, DLSS frame generation, an F1
settings menu and an F3 stats panel for RTX cards. This fork keeps all of that and
changes what holds the game back on a mid-range PC.

## Why this fork

On the PC above, upstream VIctory-NVIDIA ran at **10 to 20 frames a second** with things
missing from the picture. Its own logs said why:

1. **The frame waits for the CPU, not the graphics card.** Each frame spent 24 to 32 ms
   on the CPU preparing the console's command lists, against 2 to 19 ms on the card.
   Lowering the resolution does not help a frame like that. How the CPU's cores are used
   does.
2. **Missing objects were shaders not made yet.** The title made 88,576 different
   pipelines (shader combinations) in earlier runs. Each one is translated and compiled
   the first time it is needed. Until then its draws are left out: up to 187 a frame in
   the first minutes, and single frames of up to 330 ms.
3. **Windows 10 does not know which cores are fast.** The title pins each of its threads
   to one core, as on the console's eight identical cores, and VIctory passed those pins
   straight to Windows. On a CPU with P-cores and E-cores, a pin can hold a thread on a
   busy or slow core while a fast one stands idle. Windows 11 has hardware hints for
   this; Windows 10 has none.
4. **8 GB of video memory is tight for frame generation**, which needs room of its own.

## What this fork changes

| Change | What it does | Switch to undo it |
|---|---|---|
| **Shaders preloaded before the game starts** | Every start first checks, in a few seconds, whether this build's shaders and pipelines are made for your driver and settings. If they are not, it makes them first, the pipelines earlier runs drew with leading, on every CPU thread at idle priority, with progress and the time left shown. It continues where it stopped if closed. The few new pipelines a session finds are made while playing, as before. | `VICTORY_AUTO_PRELOAD=0` |
| **Compute shaders that were dropped on NVIDIA** | Console compute programs written for 64-lane waves that no other form translates for NVIDIA's 32-lane waves now take the wave-wide branches as a last resort, instead of never running. 20 more of the title's programs run: projected decal trails (tyre and liquid trails), particles emitted from models, the water's volumetric light and hair shadow masks. Every other shader is translated byte for byte as before. | `VICTORY_WAVE_LAST_RESORT=0` |
| **The title's thread pins** (opt-in) | `VICTORY_TITLE_AFFINITY=fast` drops the title's own one-core pins and has its threads prefer the P-cores of a CPU with E-cores; `free` lets Windows place them. Measured slower here (the layer's submitting thread needs those cores), so the pins are kept by default. | (default) |
| **Memory for 8 GB cards** | Less room held back for render targets on Series S, the texture pool off at 8 GB or less (no wasted blocks), and optionally the largest level of very big textures left out so frame generation fits. | `VICTORY_CARD_ROOM_FOR_TARGETS_MB`, `VICTORY_TEXTURE_POOL=1` |
| **A build for your own CPU** | `cargo build --profile native` with `-C target-cpu=native`: whole-program optimisation and AVX2, which the plain release build does not use. The release here is built for any AVX2 CPU. | (build `--release` instead) |
| **Preload tools** | `victory play --preload-only` (`Preload-Tuned.cmd`) preloads with a start's settings and stops; repeat preloads skip work already done, and pipelines your settings leave out on purpose are no longer retried every time. | |
| **Frame-rate report** | `scripts\fps-report.ps1` reads a run's log: median and worst-tenth frame rate, CPU against GPU time per frame, and draws still dropped for want of a pipeline. | |

Details, and the numbers behind each choice: [docs/8gb-cards.md](docs/8gb-cards.md).

## Where it stands

Tested on one PC: Windows 10 22H2, Core i5-14400F, 32 GB RAM, **GeForce RTX 4060 8 GB**
(driver 621.24), Series S profile at 540p with DLSS Performance to 1080p, frame
generation 2x.

| | |
|---|---|
| Pipelines the title made in earlier runs | 88,576, of which 2,809 were drawn with |
| First preload | about 1,000 pipelines a minute on 16 threads: 82 minutes, once per build or graphics driver |
| Later starts | straight into the game once the preload is done (the check takes about 3 s) |
| Frame rate, standing in the world | **20.0 rendered** a second (median of 150 s, worst tenth 19.4), so **about 40 shown** with frame generation |
| Upstream's release on the same PC and spot | 18.1 rendered |
| Pipelines compiled while playing, after the preload | none |
| Shaders | 25,780 of the title's 26,177 programs translate (20 more than upstream); all compute programs validate with `dxil.dll` and compile in the NVIDIA driver |

Where a frame goes: about 30 ms of each 50 ms is the layer preparing the console's command
lists on the CPU, so a faster graphics card or a lower resolution changes little; a faster
CPU does. About 600 draws a frame are the title's ray-tracing passes, left out on purpose,
and about 260 belong to two programs that still do not translate (groups of 1024 threads
whose LDS is the whole 32 KiB).

Be realistic about frame rates. Upstream's own PC (RTX 5070, Ryzen 7 9800X3D) renders
26 to 30 frames a second, and the title's own pace is 30. Others measured about 21
rendered and 42 shown with frame generation on an RTX 4060. Frame generation (2x at most
on RTX 40 cards) doubles what is shown, not what is rendered.

What is known to be wrong is listed in
[docs/README-VIctory-NVIDIA.md](docs/README-VIctory-NVIDIA.md#where-it-stands): no ray
tracing (an estimate stands in), and the rest as upstream.

## Quick start: how to run it

**The easy way: one file, nothing to build**

1. Download `victory.exe` from the
   [latest release](https://github.com/zexulz/zexulz-port/releases/latest). (A release can
   be behind `main`; its notes say what it has. Building it yourself, below, gives the newest.)
2. Put it into the folder of **your own dump** of the title's Xbox Series build v1.0.2.1,
   next to `game_scarlett_master.exe`.
3. Double-click it. Windows may say the publisher is unknown (the file is not signed):
   "More info", then "Run anyway".

- The first start asks once whether to download NVIDIA's DLSS and frame generation files
  (about 70 MB) from NVIDIA's own GitHub. They are NVIDIA's and are not part of this
  program; say no and the game still runs, with its own upscaling and no frame generation.
- **On Windows 10** the first start also offers Microsoft's newer Direct3D 12 runtime
  (the D3D12 Agility SDK, `D3D12Core.dll`, about 22 MB from nuget.org) into a `D3D12`
  folder beside `victory.exe`: Windows 10's own stops at shader model 6.5 and the
  translated shaders need 6.6. `victory.exe get-d3d12` does the same by hand.
- **Then the shaders are preloaded, once.** The window says why, shows progress and the
  time left, and starts the game when done. Close it to stop; the next start goes on from
  there. A new version of this program or a new graphics driver needs it again. The
  graphics driver keeps what it compiled **per program path**, so keep `victory.exe` where
  you first ran it.
- **The first start of each new version restarts by itself once**, about 10 seconds
  after it loads into the game (frame generation's first run otherwise stays slow).
- Settings, saves, caches, logs and the downloads are kept under `%LOCALAPPDATA%\victory`.
  C: drive full? `setx VICTORY_HOME D:\victory` once, then start from a new window.
- You need Windows 10 or 11, a CPU with AVX2, 32 GB of RAM or more, an SSD with room for
  the shader cache (the graphics driver's grows by tens of GB), and an NVIDIA GeForce RTX
  card with a recent driver (RTX 40 or later for frame generation, with
  hardware-accelerated GPU scheduling on). This repository and its releases contain no
  game files.

**In the game**

- **F1** brings up the settings menu (arrow keys pick and change, Enter does it): DLSS,
  frame generation, frame rate cap, console profile, picture size and more.
- **F3** shows the stats panel (frame rate, frame generation, draws, GPU and memory).

**Settings for an 8 GB card** (what this fork runs with; F1 sets the first five, the rest
go into `%LOCALAPPDATA%\victory\victory-settings.txt`, one per line):

```
VICTORY_MENU_CONSOLE=series-s
VICTORY_MENU_DLSS=performance
VICTORY_MENU_S_RES=540
VICTORY_MENU_FRAMEGEN=2
VICTORY_MENU_FPS=60
VICTORY_TEXTURE_SKIP_LEVELS=1
VICTORY_TEXTURE_SKIP_MIN=2048
VICTORY_TEXTURE_ROOM_PERCENT=82
VICTORY_WINDOWS_BAR_MB=1024
VICTORY_PLACED_ORDER=1
VICTORY_THIN_THREADS=12
VICTORY_UNDER_THREADS=8
VICTORY_LAND_THREADS=6
```

Also: close browsers, Discord and overlays before playing (they hold video memory), set
NVIDIA Control Panel's shader cache size to Unlimited and power management to Prefer
maximum performance, and let Windows manage the page file.

**How fast does it run on your PC?** After playing a few minutes:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\fps-report.ps1
```

**Building it yourself instead**

Install [Rust](https://rustup.rs) (the toolchain is pinned in `rust-toolchain.toml`) and
the [Visual Studio Build Tools](https://visualstudio.microsoft.com/visual-cpp-build-tools/)
with "Desktop development with C++", then in PowerShell:

```powershell
git clone https://github.com/zexulz/zexulz-port
cd zexulz-port
$env:RUSTFLAGS = '-C target-cpu=native'
cargo build --locked --profile native -p victory
copy target\native\victory.exe 'D:\Games\MyDump\'
```

Put the path to **your** dump's folder (the one with `game_scarlett_master.exe`) in the
last line, then double-click `victory.exe` there, as above. `-C target-cpu=native` builds
for your own CPU (leave it out for a build that runs on any x64 CPU). A plain
`cargo build --release --locked -p victory` works too, slower at run time.

The script launcher of upstream still works:
`scripts\play-nvidia.ps1 -Exe 'D:\Games\MyDump\game_scarlett_master.exe' -Build native`
(add `-Preload` to preload first; the automatic preload is `victory.exe`'s). Its options
and the rest of the set-up by hand are in
[docs/README-VIctory-NVIDIA.md](docs/README-VIctory-NVIDIA.md#how-to-run-it).

## Switches added here

| Switch | Default | What |
|---|---|---|
| `VICTORY_AUTO_PRELOAD` | on | `0`: a start never preloads by itself |
| `VICTORY_PRELOAD_JOBS` | every logical core | processes and threads of a preload |
| `VICTORY_TITLE_AFFINITY` | `as-set` | the title's thread pins: `as-set` (as the title sets them), `fast` (P-core preference), `free` (Windows decides) |
| `VICTORY_WAVE_LAST_RESORT` | on | `0`: console wave64 compute programs with no other 32-lane form are dropped again |
| `VICTORY_TEXTURE_SKIP_LEVELS`, `VICTORY_TEXTURE_SKIP_MIN` | off | leave out the largest level(s) of block-compressed textures of at least that size |
| `VICTORY_TEXTURE_POOL` | off at 8 GB or less | the 64 MiB texture blocks |
| `VICTORY_CARD_ROOM_FOR_TARGETS_MB` | 1,536 on Series S | room kept for render targets not made yet |

Every `VICTORY_...` switch is described in a comment where the code reads it.

## How it works, and the findings

- [docs/8gb-cards.md](docs/8gb-cards.md): this fork's changes and their measurements.
- [docs/README-VIctory-NVIDIA.md](docs/README-VIctory-NVIDIA.md): the upstream fork's
  README (frame generation per card, options, known problems).
- [docs/README-foxhound.md](docs/README-foxhound.md): foxhound's (warming up, switches).
- [docs/architecture.md](docs/architecture.md), [docs/findings.md](docs/findings.md),
  [docs/dlss.md](docs/dlss.md), [docs/windows-memory.md](docs/windows-memory.md).

## Credits

A tree of other people's work with a little on top; the history is kept.

- **[trustno1-coder/VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA)**:
  the base of this fork, and through it
  **[foxhound](https://github.com/readmet3xt-lab/foxhound)**,
  **[VIctory](https://github.com/Marvisak/VIctory)** by Marvisak and its contributors,
  and every fork and contributor their READMEs name.
- [trustno1-coder/VIctory-NVIDIA#196](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/196)
  and [#730](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/730): the 8 GB-card
  measurements and the native build this fork takes up.
- NVIDIA Streamline, DLSS and Reflex are NVIDIA's; they are loaded at run time from a
  folder you supply.
- Much of this fork's code was written with [Claude Code](https://claude.com/claude-code).

## License

GPL-3.0-or-later, as VIctory and its forks. See [LICENSE](LICENSE); the one file that is
not covered is named in [docs/asset-policy.md](docs/asset-policy.md).
