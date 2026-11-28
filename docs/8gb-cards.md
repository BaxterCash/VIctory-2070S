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
| Frame generation shown on an 8 GB card | nothing said | a warning in the log at the start | |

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
  still kept. The same
  finding, and 1,536 as the value that works, are in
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

## Settings to use (F1)

| F1 | Value | Why |
|---|---|---|
| CONSOLE | SERIES S | 1280x720 inside, 1920x1080 out: the title's own memory sizes for a console with less memory |
| DLSS | PERFORMANCE (540p) | the least the card renders; QUALITY (720p) for a sharper picture once it runs evenly |
| FRAME GENERATION | OFF | 1.5 to 2 GB of the card. In the run above the rendered rate was 10 to 20 a second, below what frame generation keeps pace with: Streamline reset its frame timer 135 times |
| FPS cap | 30 | the title's own; 60 asks the title for twice its frame rate on a PC that does not reach 30 |

The same from the command line:

```powershell
.\target\release\victory.exe play 'D:\Games\MyDump\game_scarlett_master.exe' --series-s --dlss performance --no-framegen-ready --fps 30
```

What F1 saved (`%LOCALAPPDATA%\victory\victory-settings.txt`) goes over the
command line at every start: set the values there, or delete the file.

Frame generation can work on 8 GB, but only with more of the card given up
elsewhere: #196's best run (21 rendered, 42 shown) also left the largest level
out of big textures (`VICTORY_TEXTURE_SKIP_LEVELS`, not in this branch).

## Windows

- **Page file: let Windows manage it.** The process commits about 20 GB. With
  32 GB of RAM and a small fixed page file, a scene load can reach the commit
  limit and close the game ([Windows memory troubleshooting](windows-memory.md)).
- **Close what uses the card's memory**: browsers, Discord (or its hardware
  acceleration), animated wallpapers, recording overlays. In the run above
  other programs held about 850 MB of the card before the game started.
- Hardware-accelerated GPU scheduling on (frame generation needs it; it does
  no harm without).

## What to expect

#196's runs without frame generation on an RTX 4060 (Ryzen 5 7600, 16 GB):
a median of 19 to 23 frames a second rendered in the world (runs A, B, F, G,
H). This branch's changes have unit tests; they have not been measured in
the game yet, so a run's log is welcome. The first run of a
new build stutters while pipelines are made ([foxhound's README](README-foxhound.md),
*Warming up*).
