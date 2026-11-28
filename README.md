# CHROMA-SYNTAX

A dark 2.5D platformer about Rein, a fox shapeshifter, escaping the underground tiers of a cathedral-city.
Made in **Godot 4.7** by a team of three for **GitHub Game Off 2026** (theme: **SHIFT**).

> Story, world and characters (UA) — [`STORY.md`](STORY.md) · mechanics — [`MECHANICS.md`](MECHANICS.md) · devlog — [`DEVLOG.md`](DEVLOG.md)

## Theme: SHIFT
- Rein **shifts form** — fox for fighting and climbing, hare for speed (hold Run while standing to open the form wheel).
- The world shifts around you: a sluice bursts and floods the sewer, the flood turns the pipes into rapids, a drained cistern turns into an arena.

## The jam level — Tier 1 «The Underground»
One continuous map, no loading screens: **Prison → Sewer → Pipes → Cistern → Ossuary**.
- **The Flood** — the sluice bursts behind you; outrun the wave, turn the valve, drop into the collector.
- **The Rapids** — the current carries you through the pipes; jump the debris and the breach.
- **The Cistern** — turn the winch to drain the second hall and fight the rat mother.
- **The Ossuary** — hide in the niches from Hunters with lanterns; knock them out from behind.

## Controls
| Action | Keyboard | Gamepad |
|---|---|---|
| Move | A / D | Left stick |
| Jump / climb ladder | W / Space | A |
| Crouch / slide (while running) | S | Stick down |
| Run | Shift | RT |
| Dash | Q | B |
| Use | E | X |
| Punch (3-hit combo) | C / LMB | LB |

Esc / Start — pause. Keys can be rebound in Settings. Languages: English, Ukrainian.

## Run from source
1. Install **Godot 4.7** (Forward+).
2. Godot → **Import** → `project.godot` (first open imports all assets).
3. **F5**.

Tests (headless): `godot --headless --path . -s tests/<name>_test.gd`

## Structure
```
scenes/   menu.tscn, main.tscn
scripts/  main.gd (game loop) · player.gd · env3d.gd (2.5D world) · levels/level_09.gd (Tier 1 — one map of levels 5–8)
          models/ (procedural 3D: prison, sewer, cistern, ossuary, foundry) · rats.gd · dead_end.gd · story.gd
shaders/  water, lava, post-processing, 3D pixel outline
tools/    asset generators (sprites, textures, bones), model previews, video recorders for devlogs
tests/    headless gameplay tests
fonts/    Press Start 2P, JetBrains Mono (SIL OFL)
```

## Credits
Team of three. Fonts: Press Start 2P, JetBrains Mono (SIL Open Font License).
