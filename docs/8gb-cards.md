# 8 GB cards

For GeForce RTX cards with 8 GB of their own memory (RTX 4060, 4060 Ti 8 GB,
3070, 3060 Ti...) on a PC with 32 GB of RAM. On these cards the card's memory,
not the shader work, is what runs out first: Windows gives the process a
budget of 7.0 to 7.3 GB of the 8.

## What changes by itself on such a card

| | Before | Now | Switch that still wins |
|---|---|---|---|
| Room kept for render targets not made yet | 3,072 MiB, on Series S never given back | Series S 1,536 MiB, Series X 3,072 MiB, never more than three tenths of the budget; given back once the targets settle, as before | `VICTORY_CARD_ROOM_FOR_TARGETS_MB` |
| Texture pool (64 MiB blocks) | on | off at a budget of 8 GiB or less, on above | `VICTORY_TEXTURE_POOL=1` / `0` |
| Frame generation shown on an 8 GB card | nothing said | a warning in the log at the start, unless texture levels are left out for it (below) | |

The first two give back up to 2.4 GB of the card. The numbers behind them,
from one RTX 4060 run (Series S, DLSS Performance, frame generation 2x, i5-14400F,
32 GB, 2026-11-28):

```
the texture queue's room: 6309 MB in use - 823 MB free in texture blocks
  + 124 MB kept for card copies of title buffers + 1594 MB kept for render targets
  = 7204 MB against a line of 5681 MB (80.0 % of a budget of 7101 MB)
```

- **1,594 MB kept for render targets, for the whole 75 minutes.** The room is
  given back once the targets hold half of it and have stopped growing.
  Series S's targets level off at about 1.5 GB (here 1,478 MB), under half of
  3,072 MiB, so it never was. With 1,536 MiB it goes once the world's targets
  have not grown for 20 seconds (`VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS`), and
  before the world (652 MB of targets in the runs `resource.rs` cites) it is
  still kept. The same finding, and 1,536 as the value that works, are in
  [#196](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/196); the
  three-tenths cap for Series X is from
  [#730](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/730).
- **823 MB free in texture blocks**: parts of partly used 64 MiB blocks that
  textures of other sizes cannot use. #196 measured 1.2 to 1.7 GB of them, and
  a driver fault, on the same card; its runs with the pool off had none, and
  no lower frame rate. The pool is there because a texture's own allocation is
  slow when 24,000 come at once (`crates/victory-gpu/src/pool.rs`); on an 8 GB
  card they wait for room in the budget anyway.
- **The 80 % line** is what frame generation costs: on from the start, the
  launcher holds a fifth of the budget back for it (1.5 to 2 GB). With it off
  the line is 90 %.

The log says what was chosen, once, near the start:

```
texture pool chosen by the card: off at a budget of 8 GiB or less ... on=false budget_mb=7101
room kept for render targets not made yet ... mb=1536 budget_mb=7101 series_s=true
```

and, in the world, `0 MB kept for render targets` once the targets settle.

## Settings for the most frames

Both start from the F1 menu (CONSOLE, DLSS, FRAME GENERATION, the frame rate
cap). The other lines go into `%LOCALAPPDATA%\victory\victory-settings.txt`
beside what F1 saved: every `VICTORY_...` line there that is not a
`VICTORY_MENU_...` one is applied as a switch at every start.

### Most frames shown: frame generation with smaller big textures

What [#196](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/196) found
best on an RTX 4060 (its run J: 21.4 rendered a second median, twice that
shown, 5.7 GB flat, no errors, every texture in):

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
```

- `VICTORY_TEXTURE_SKIP_LEVELS=1` with `..._SKIP_MIN=2048` leaves the largest
  level out of the host copies of block-compressed textures of 2048 texels
  and more (a quarter of their memory; the next level is shown, the picture
  a little softer up close). This is what makes room for frame generation:
  without it the same card ran out at 2 to 13 minutes (#196 runs C to E).
- `VICTORY_WINDOWS_BAR_MB=1024`: up to 1 GiB of the title's windows lie in the
  card's memory and the CPU writes them through the resizable BAR: no copy to
  send each frame (`shadow.rs`: a frame of 32 ms instead of 36; #196 run B:
  +13 % median with DLSS Performance). Needs resizable BAR on and a system
  and driver with GPU upload heaps; without them the log says
  `card memory the CPU maps supported=false` and nothing changes.
- `VICTORY_PLACED_ORDER=1`: a submission is no longer held 40 to 60 ms for a
  small copy written at its place in a list (run n19).
- The cap is of rendered frames: 60 never binds at 20 to 30 rendered, and
  lets lighter places go faster. 30 is the title's own.

Frame generation adds about a rendered frame of latency (Reflex is on with
it), and starts over after a frame of more than 100 ms (Streamline's own
limit: 146 times in the run above, at 10 to 20 rendered a second).

### Lowest latency: no frame generation

The same without `VICTORY_MENU_FRAMEGEN=2` (F1: FRAME GENERATION OFF), and
without the three `VICTORY_TEXTURE_...` lines, which only make room for frame
generation: sharper textures, 20 to 23 frames a second rendered (#196 runs
A, B, F, H).

From the command line, for a start without F1's file:

```powershell
.\target\release\victory.exe play 'D:\Games\MyDump\game_scarlett_master.exe' --series-s --dlss performance --no-framegen-ready --fps 60
```

## A build for this PC, and its pipelines made ahead

- **`-Build native`** (`scripts\play-foxhound.ps1 -Exe ... -Build native`,
  from #730): whole-program optimisation and the CPU's own instructions
  (AVX2, FMA, BMI2 on an Intel 12th to 14th gen; the plain release build uses
  none past SSE2). On this card the frame waits on the CPU side: 24 to 32 ms
  a frame preparing the lists against 2 to 19 on the card in the run above.
  The exe runs only on such a CPU.
- **Make the pipelines ahead once** (`victory preload`, or `-Preload` on a
  start): every shader translated and every pipeline made before the game
  starts, with the same switches (the translations depend on them) and from
  the same folder (the driver keeps what it compiled per program path).
  #196: 38.6 minutes once on a Ryzen 5 7600, no first-run stutter after it.
  In the first minutes of the run above up to 187 draws a frame were dropped
  for want of a pipeline, and single frames took up to 330 ms.

## Processors with E-cores (Intel 12th to 14th gen), above all on Windows 10

- **The title's own thread pins** (`VICTORY_TITLE_AFFINITY`): the title pins
  each of its threads to one core with `SetThreadGroupAffinity`, built from
  what `GetLogicalProcessorInformation` says of the PC. `fast` drops the pins
  and has those threads ask for the P-cores instead; `free` lets Windows place
  them; `as-set` (the default) keeps them, as before. The title reads its pins
  back as it set them either way, and the log names each pin it asked for.
  **Measured, and kept as set:** on the i5-14400F (standing in the world,
  medians of 150 s) as set 20.0 fps, `fast` 18.3 and 17.5. The frame waits for
  the layer's submitting thread, which asks for the P-cores itself; the
  title's threads asking for them too took them from it.
- **`victory play --preload-only`** (`Preload-Tuned.cmd`): the preload of
  `--preload`, with the same settings as a start, and then it stops, without
  the title. Run it from the folder you play from.
- **A start preloads by itself first** when it needs to: `play` asks
  `victory warm --status` (with the start's settings) and preloads before the
  title when the shaders are not all translated for this build, settings and
  driver, when a pipeline earlier runs drew with is not made, or when more
  than a fiftieth of all known pipelines (at least 200) are not. Otherwise it
  says how many are made and goes on. `VICTORY_AUTO_PRELOAD=0` in
  `victory-settings.txt`: never. On an RTX 4060 with an i5-14400F
  (2026-11-28) the title's runs knew 88,576 pipelines, 2,809 of them drawn
  with; the preload made about 1,000 a minute on 16 processes, so the first
  one is about 90 minutes, once per build or driver.
- **Preloads use every logical core** (`VICTORY_PRELOAD_JOBS` still wins):
  the processes that make pipelines run at idle priority, so the rest of the
  PC goes first.
- **A preload skips translating every shader again** when it was done for
  the same build, settings and driver (`preload-shaders.txt` in the cache's
  `pipelines`), and **pipelines that came out with no host pipeline** (left
  out on purpose by `VICTORY_LEAVE_OUT`, `VICTORY_WATER_LIGHT`,
  `VICTORY_BVH_BUILDER`, `VICTORY_RT_RESOLVE` or `VICTORY_ACTIVATE_RAYS`,
  refused, or not translating) are noted under those switches
  (`warm-none.txt`): not tried by every preload again, not counted as missing.
- **Worker pools for 16 logical CPUs**: `VICTORY_THIN_THREADS=12`,
  `VICTORY_UNDER_THREADS=8`, `VICTORY_LAND_THREADS=6`, as
  `scripts\play-gta6-framegen.ps1` sets them (measured there on an RTX 4070
  SUPER: heavy scenes +22-29 %); `victory play` itself does not, so they go
  into `victory-settings.txt`. On the i5-14400F standing still: 18.3 fps with
  them, 18.6 without (within the noise); the best run (20.0) had them.

## Compute programs written for the console's 64-lane waves, on NVIDIA

NVIDIA runs waves of 32 lanes and refuses `WaveSize(64)`. A console wave64
compute program whose cross-lane code does not fit any exact form was dropped:
its dispatches never ran. As a last resort (`VICTORY_WAVE_LAST_RESORT`, on;
`0`: dropped as before) such a program now takes the wave-wide branches
(`widen`, as the hand-checked digest list already did) for any group of whole
console waves: a group of one console wave meets at group barriers every
thread reaches, a group of several meets per console wave with bounded waits.
Only programs that translated in no other way change.

Measured over the title's 26,177 programs (build 1.0.2.1, 32-lane host): the
same 25,760 emitted byte for byte as before, 20 more compute programs emitted,
all 2,675 compute programs validated by `dxil.dll` and made into pipelines by
the NVIDIA driver (`victory translate --list --validate --pipelines`). The 20:
projected decal trails (tyre and liquid trails, 9), particles emitted from
models (7), the water's volumetric light (2) and hair shadow masks (2). Still
not translating: two programs of 1024 threads whose LDS is the whole 32 KiB
(no dword left for the two host waves of a console wave to meet in), and five
with a descriptor read only as data.
- **`scripts\fps-report.ps1`**: the newest run's frame rate (median, worst
  tenth), CPU against GPU time a frame, and draws dropped for want of a
  pipeline, from its log.

## Windows

- **Page file: let Windows manage it.** The process commits about 20 GB. With
  32 GB of RAM and a small fixed page file, a scene load can reach the commit
  limit and close the game ([Windows memory troubleshooting](windows-memory.md)).
- **Close what uses the card's memory**: browsers, Discord (or its hardware
  acceleration), animated wallpapers, recording overlays. In the run above
  other programs held about 850 MB of the card before the game started.
- Hardware-accelerated GPU scheduling on (frame generation needs it).
- NVIDIA Control Panel: shader cache size *Unlimited* (the pipelines made
  ahead are kept there), power management *Prefer maximum performance*.

## What to expect

#196's runs on an RTX 4060 (Ryzen 5 7600, 16 GB): 20 to 23 frames a second
rendered in the world without frame generation, about 21 rendered and 42
shown with it as above. This branch's own changes have unit tests; they have
not been measured in the game yet, so a run's log is welcome.
