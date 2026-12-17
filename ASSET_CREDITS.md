# Asset credits & licences

**Neon Rush contains no third-party art, audio, font or model files.** Every
asset in this project was authored procedurally, inside this project, by the
code that ships with it. That is a deliberate choice: it keeps the art style
consistent, removes every licence question, and means the whole game can be
regenerated from source.

---

## 1. 3D models, materials, meshes, textures

| Asset | Source | Author | Licence |
|---|---|---|---|
| All 3D geometry (corridor, buildings, obstacles, trains, coins, power-ups, character, skyline) | Generated at runtime in GDScript from Godot primitive meshes (`BoxMesh`, `SphereMesh`, `CylinderMesh`, `TorusMesh`, `QuadMesh`, `PlaneMesh`) | This project (`scripts/systems/palette.gd`, `scripts/environment/*`, `scripts/player/player_visuals.gd`, `scripts/collectibles/*`) | CC0 1.0 — public domain, no attribution required |
| All materials (neon emissive strips, metals, glass panels, blob shadows) | `StandardMaterial3D` instances created and cached in code | This project (`scripts/systems/palette.gd`) | CC0 1.0 |
| All textures | None — no image textures are used anywhere. Detail comes from geometry, emissive strips and post-processing | This project | CC0 1.0 |
| Project icon | Hand-written SVG, `icon.svg` | This project | CC0 1.0 |

## 2. Sky and visual effects

| Asset | Source | Author | Licence |
|---|---|---|---|
| Night sky (gradient, magenta horizon haze, procedural stars, moon) | GLSL sky shader written for this project, `assets/sky_neon.gdshader` | This project | CC0 1.0 |
| Particle effects (coin pops, crash debris, boost trail, shockwave rings) | `GPUParticles3D` + `ParticleProcessMaterial` created in code, `scripts/systems/fx.gd` | This project | CC0 1.0 |
| Environment settings (glow, SSAO, fog, tonemapping) | Godot `Environment` resource configured in code, `scripts/main/main.gd` | This project | CC0 1.0 |

## 3. Audio

All audio is digitally synthesised by `tools/generate_audio.py` (pure Python
standard library: oscillators, noise, ADSR-style envelopes, one-pole filters,
feedback delay, stereo panning and Haas offsets), then encoded to OGG Vorbis
with ffmpeg.

| File | Content | Duration | Licence |
|---|---|---|---|
| `assets/audio/music_run.ogg` | 120 BPM synthwave run loop (kick/snare/hats, saw bass, 16th arpeggio, pad, lead motif), 32 bars, seamless | 64.0 s | CC0 1.0 |
| `assets/audio/music_menu.ogg` | 100 BPM menu loop (pads, soft arpeggio, sparse pulse), 16 bars, seamless | 38.4 s | CC0 1.0 |
| `assets/audio/sfx_coin.ogg` | Two-tone bell ding | 0.34 s | CC0 1.0 |
| `assets/audio/sfx_jump.ogg` | Rising blip | 0.30 s | CC0 1.0 |
| `assets/audio/sfx_land.ogg` | Landing thud | 0.26 s | CC0 1.0 |
| `assets/audio/sfx_slide.ogg` | Filtered noise whoosh | 0.55 s | CC0 1.0 |
| `assets/audio/sfx_crash.ogg` | Distorted impact | 1.00 s | CC0 1.0 |
| `assets/audio/sfx_magnet.ogg` | Ascending arpeggio | 0.90 s | CC0 1.0 |
| `assets/audio/sfx_boost.ogg` | Rising sweep + shimmer | 1.00 s | CC0 1.0 |
| `assets/audio/sfx_click.ogg` | UI click | 0.12 s | CC0 1.0 |
| `assets/audio/sfx_hover.ogg` | UI hover tick | 0.09 s | CC0 1.0 |
| `assets/audio/sfx_record.ogg` | New-record fanfare | 1.60 s | CC0 1.0 |

## 4. Fonts

| Asset | Source | Licence |
|---|---|---|
| UI font | Godot's built-in default project font, **Open Sans SemiBold**, embedded in the engine binary (no font file ships with this project) | SIL Open Font License 1.1 (Open Sans is distributed by Google Fonts under the OFL; the copy used is the one bundled with Godot) |

Headings get their heavier weight from `FontVariation.variation_embolden`
(Godot's *faux bold*), so no additional font files are required.

## 5. Engine and tools

| Component | Version | Licence |
|---|---|---|
| [Godot Engine](https://godotengine.org) | 4.8.stable | MIT |
| ffmpeg (build-time only, used to encode the generated audio to OGG) | 7.x/9.x local build | LGPL/GPL — used as a command-line tool, not linked into the game |
| Python (build-time only, runs `tools/generate_audio.py`) | 3.14 standard library | PSF licence |

## 6. Design inspiration

The game is inspired by the endless-runner genre (three lanes, jump/slide/lane
change, procedural corridor, coin trails, power-ups). **No assets, code, art,
audio, level data or trademarks from any commercial game — including Subway
Surfers — are used, referenced or redistributed here.** All names, signage text
("NEON", "RUSH", "METRO", "GRID 7", …), colours and geometry in this project are
original.

## 7. Code and documentation provenance

| Component | Author |
|---|---|
| GDScript, GLSL sky shader, test harnesses, `tools/generate_audio.py`, all documentation | Written by **Hermes Agent** (an AI coding agent, Nous Research) from a written brief, in a single session |
| The brief, play-testing, bug reports, and the decision to publish | The repository owner |

The project was created as an experiment in AI-assisted development. Verification
(automated regression suite, performance soak and rendered-screenshot review) was
part of the brief, and the defects it found are documented in the README. No code
was copied from any other project, and no third-party assets are included.

## 8. Verification

Everything listed above is included in this repository, so the asset manifest can
be checked directly:

* `find . -name "*.png" -o -name "*.jpg" -o -name "*.glb" -o -name "*.gltf" -o -name "*.obj" -o -name "*.fbx"` → nothing
  outside `screenshots/` (which the test harness renders)
* `find assets -type f` → `sky_neon.gdshader` plus the twelve generated `.ogg` files
* `python3 tools/generate_audio.py` → regenerates `assets/audio/*.ogg` from source