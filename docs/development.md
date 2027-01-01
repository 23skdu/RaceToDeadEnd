# Race to Dead End - Development Guide

This guide covers everything you need to know to contribute to the project: setup, architecture, testing, coding conventions, and common development tasks.

---

## Quick Start

### Prerequisites

- **Godot 4.7.2+** - Download from [godotengine.org](https://godotengine.org)
- **Git** - For version control
- **Python 3** - For asset, coverage, deadcode, and tooling checks (`make deps-python` sets up `venv/`)
- **VS Code** (optional) - Recommended with the [Godot Tools](https://marketplace.visualstudio.com/items?itemName=geequlim.godot-tools) extension

### Setup

```bash
git clone https://github.com/23skdu/RaceToDeadEnd.git
cd RaceToDeadEnd
make deps
make import
```

1. Run `make run` (or open Godot → Import `project.godot` and press **F5**)
2. Run `make check` to verify lint, docs, deadcode, 100% coverage, Python tests, and all GUT test suites
3. See [Controls](#controls) and [Boss Guide](bosses.md) below

### Controls

| Action | Key |
|---|---|
| Move left/right | A / D |
| Double-tap weave/dodge | Tap A/A or D/D within 0.25s |
| Primary fire (machine gun) | Space |
| Secondary fire (missile/mine/EMP) | Shift |
| Cycle secondary weapon | Q |
| Boost (2× speed, 1.5s) | Tab |
| Take screenshot | F12 (saves PNG to `user://screenshots/`) |

---

## Architecture

### Scene Tree

```text
Main.tscn (entry point)
└── CanvasLayer
    ├── StartButton → Game.tscn
    ├── GarageButton → Garage.tscn
    ├── OptionsButton
    └── QuitButton

Game.tscn (gameplay root)
├── World (Node2D)
│   ├── Highway (procedural road generator)
│   ├── Spawner (enemy wave spawner)
│   └── Player/Interceptor (CharacterBody2D)
└── UI (CanvasLayer)
    ├── HUD
    └── GameOver

Garage.tscn (meta-progression shop)
```

### Autoload Singletons

| Singleton | Path | Responsibility |
|---|---|---|
| `GameManager` | `scripts/autoload/GameManager.gd` | Game state, scoring, difficulty curve, save/load |
| `ScoreManager` | `scripts/autoload/ScoreManager.gd` | Kill registration, pickup handling, score popups |
| `AudioManager` | `scripts/autoload/AudioManager.gd` | Procedural 8-bit SFX/music synthesis, audio pooling |
| `Constants` | `scripts/autoload/Constants.gd` | Game-wide constants (lanes, speeds, colors) |
| `ObjectPool` | `scripts/autoload/ObjectPool.gd` | Generic object pool (enemies, bullets, pickups) |
| `CameraShake` | `scripts/autoload/CameraShake.gd` | Screen shake + gamepad rumble |
| `TransitionLayer` | `scripts/autoload/TransitionLayer.gd` | Fade-to-black scene transitions |
| `PackManager` | `scripts/autoload/PackManager.gd` | Asset pack management |
| `SettingsManager` | `scripts/autoload/SettingsManager.gd` | Audio/video/input settings |
| `ScreenshotManager` | `scripts/autoload/ScreenshotManager.gd` | In-game `F12` viewport screenshot capture & PNG export |

### Collision Layers

| Layer | Entity | Notes |
|---|---|---|
| 1 | Player, obstacles, triggers, enemy bullets | Player body + ice/bridge areas |
| 2 | Enemies, player bullets, mines, EMP | Enemy bodies + offensive weapons |
| 4 | Drone bombs | Dropped by Void Drones |

**Mask rules:**
- Player bullets: `collision_mask = 2` → hits enemies
- Enemy bullets: `collision_mask = 1` → hits player
- Mines/EMP: `collision_mask = 2` → hits enemies only

### Key Signals

**GameManager:**
- `score_updated(score: int)`
- `health_updated(health: int)`
- `multiplier_updated(multiplier: int)`
- `difficulty_tier_changed(tier: int)`
- `game_over(final_score: int)`
- `game_started`
- `segment_advanced(segment: int)`

**Interceptor (player):**
- `weapon_fired(type, pos, dir)`
- `boost_activated` / `boost_depleted`
- `boost_charge_updated(charges)`
- `weapon_switched(index)`

**Enemy (base):**
- `destroyed(position, enemy_type)`

---

## Testing with GUT & Python

This project uses **GUT (Godot Unit Test) v9.7.1** for GDScript testing and Python `unittest` for tooling scripts.

### Install GUT

GUT is **not committed** to the repository. Install it locally with `make deps` (or `make install-gut`):

```bash
make deps
make import
```

### Run Tests & Quality Gates

```bash
make check          # Full verification (Godot, lint, lint-docs, deadcode, 100% coverage, Python tests, GUT)
make test           # Run all GUT suites (unit, integration, fuzz, regression)
make test-python    # Run Python utility script unit + fuzz tests
make deadcode       # Check for unreferenced scripts/scenes and unused symbols
make check-coverage # Verify 100% unit, fuzz, and Python script test coverage
make check-assets   # Verify enemy sprite alpha channels (uses scripts/remove_bg.py for cleanup)
```

Or run GUT directly from the command line:

```bash
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit,res://tests/integration,res://tests/fuzz,res://tests/regression -ginclude_subdirs -gexit -glog=1
```

### Write Tests

Test files live in `tests/unit/` and must:
- Be prefixed with `test_` (e.g., `test_game_manager.gd`)
- Extend `GutTest` (from `res://addons/gut/test.gd`)

```gdscript
extends GutTest

func test_something():
	var result = 2 + 2
	assert_eq(result, 4, "Math should work")
```

**Key assertion helpers:**
- `assert_eq(a, b, msg)` / `assert_ne(a, b, msg)`
- `assert_gt(a, b, msg)` / `assert_lt(a, b, msg)`
- `assert_true(val, msg)` / `assert_false(val, msg)`
- `assert_is_null(val, msg)` / `assert_is_not_null(val, msg)`
- `assert_has(arr, val, msg)`
- `assert_signal_emitted(obj, signal_name, msg)`

**Lifecycle hooks:**
- `before_all()` / `after_all()` - run once per file
- `before_each()` / `after_each()` - run before/after each test
- `add_child_autofree(node)` - auto-frees nodes after test

**Testing autoloads:**
Autoload singletons are globally available during tests, but for isolated tests, instantiate them manually:

```gdscript
var gm = load("res://scripts/autoload/GameManager.gd").new()
add_child_autofree(gm)
gm._ready()
```

**Testing signals:**

```gdscript
watch_signals(gm)
gm.add_score(100)
assert_signal_emitted_with_parameters(gm, "score_updated", [[100]])
```

**Parameterized tests:**

```gdscript
func test_damage_types():
	var params = build_params([
		["rotor", 50],
		["scav", 100],
		["drone", 200],
	])
	use_parameters(params)
	var p = get_parameter()
	sm.register_kill(p[0], Vector2.ZERO)
	assert_eq(gm.score, p[1])
```

### Existing Tests

**Unit tests** (43 files in `tests/unit/`):

| File | Coverage |
|---|---|
| `test_game_manager.gd` | State, scoring, difficulty, save/load, score ticker, upgrades |
| `test_score_manager.gd` | Kill registration, civilian protection, pickups, constants |
| `test_audio_manager.gd` | SFX pooling, procedural synthesis, null handling |
| `test_constants.gd` | Lane positions, speed values, enum integrity |
| `test_constants_extended.gd` | Additional constant validation |
| `test_highway.gd` | Chunk generation, tile variants, recycling, ice/bridge |
| `test_spawner.gd` | Wave composition, pickup drops, garbage collection, timer logic |
| `test_interceptor.gd` | Lane system, weapons, boost, invincibility, weave, upgrades |
| `test_enemy.gd` | Init types, damage, death signals, hit flash, collision layer |
| `test_bullet.gd` | Init, direction, homing, nearest-finding, movement, groups |
| `test_mine.gd` | Arming, explosion, body/area triggers, collision mask |
| `test_emp.gd` | Expansion, max radius, damage, scale, groups |
| `test_drone_bomb.gd` | Detonation timing, blink warning, explosion visual, collision |
| `test_hud.gd` | Score, health, multiplier, tier, boost, weapon display |
| `test_game_over.gd` | Score display, credits, signals, visibility |
| `test_garage.gd` | Upgrade costs, max level, insufficient credits, signals |
| `test_main.gd` | Scene paths, state management, button handlers |
| `test_game.gd` | Scene paths, restart, menu navigation, game over handling |
| `test_bunny.gd` | Bunny enemy init, movement, damage, death, gating |
| `test_rotor.gd` | Rotor enemy init, movement, damage, death |
| `test_scav.gd` | Scav init, flank behavior, shooting, damage |
| `test_drone.gd` | Drone init, hover, bomb drop, damage |
| `test_bosses.gd` | BossBunny, BossSasquatch init, phases, damage |
| `test_boss_war_rig.gd` | BossWarRig init, ram attack, damage, death |
| `test_civilian.gd` | Civilian init, collision, protect bonus, speed |
| `test_object_pool.gd` | Pool creation, acquire/release, fallback, scene cache |
| `test_camera_shake.gd` | Shake intensity, duration, decay, rumble |
| `test_transition_layer.gd` | Fade-in, fade-out, scene transition signals |
| `test_pack_manager.gd` | Pack loading, asset resolution, fallback |
| `test_settings_manager.gd` | Audio/video/input settings, save/load |
| `test_input_remap.gd` | Action remapping, input event routing |
| `test_options.gd` | Options menu, settings UI, signal wiring |
| `test_pause_menu.gd` | Pause/resume, button handlers |
| `test_helpers.gd` | Utility functions, sprite scaling helpers |
| `test_sprites.gd` | Sprite scaling, texture loading |
| `test_player_sprite.gd` | Player sprite orientation, scale |
| `test_weather_system.gd` | Rain/acid/storm states, lightning, transitions |
| `test_top_weather_border.gd` | Weather overlay, border rendering, damage zones |
| `test_chain_swing.gd` | Chain swing rotation, arc, collision, damage |
| `test_poop_weapon.gd` | Poop weapon init, physics, cleanup |
| `test_baby_bunny_bomb.gd` | Bomb init, detonation, explosion, cleanup |
| `test_weapon_data.gd` | Weapon data resource, stat values |
| `test_interceptor_info.gd` | Interceptor info display, stat tracking |

**Integration tests** (2 files in `tests/integration/`):
- `test_combat_flow.gd` - Full combat loop: spawn → fight → score → game over
- `test_stress_pool.gd` - ObjectPool stress test with mass acquire/release cycles

---

## Coding Conventions

### Naming

- **Files**: `PascalCase.gd` for scripts, `PascalCase.tscn` for scenes
- **Variables/functions**: `snake_case`
- **Constants**: `UPPER_SNAKE_CASE`
- **Signals**: `snake_case` with past tense where appropriate (`game_over`, `score_updated`)
- **Private members**: prefix with `_` (e.g., `_spawn_wave`, `_score_timer`)

### Style

- Use 4-space indentation (Godot default)
- Type hints on function parameters and return types
- Use `const` for values that never change, `var` otherwise
- Group related `var` declarations together
- Use `@onready` for node references that depend on the scene tree

### Signals over Direct References

Prefer signals for cross-system communication. The GameManager emits signals that the HUD listens to - this keeps UI decoupled from game logic.

### Error Handling

- Use `ResourceLoader.exists()` before `load()` for optional assets
- Use `is_instance_valid()` before accessing node references
- Use `has_method()` for duck-typed calls (e.g., `take_damage`)

---

## Common Development Tasks

### Add a New Enemy Type

1. Create `scenes/enemies/NewEnemy.tscn`:
   - Root: `CharacterBody2D` with `collision_layer = 2`
   - Add `Sprite2D`, `CollisionShape2D`, `Timer` (HitFlashTimer)
   - Attach script extending `res://scenes/enemies/Enemy.gd`

2. Create `scenes/enemies/NewEnemy.gd`:

```gdscript
extends "res://scripts/scenes/enemies/Enemy.gd"

func _physics_process(delta: float) -> void:
	# Your AI logic here
	velocity.y = -speed
	move_and_slide()
```

3. Add to `EnemyType` enum in `Enemy.gd` and add texture, sound, and init handling

4. Add audio streams in `AudioManager.gd` (hit + death generators)

5. Add speed multiplier constant in `Constants.gd`

6. Register in `Spawner.gd`:

```gdscript
enemy_scenes["new_enemy"] = preload("res://scenes/enemies/NewEnemy.tscn")
```

7. Add to wave composition in `_get_wave_composition()`

8. Add score value in `ScoreManager.SCORE_VALUES`

9. Add pool in `Game.gd`:

```gdscript
ObjectPool.create_pool("new_enemy", NEW_ENEMY_SCENE, N)
```

### Add a New Weapon

1. Create weapon scene in `scenes/weapons/` (Area2D or Node2D)
2. Implement `init(pos: Vector2)` method
3. Handle damage via `body_entered` / `area_entered` signals
4. Wire up in `Game.gd._on_player_weapon_fired()`
5. Add to Interceptor's `secondary_ammo` array and weapon cycle

### Add a New Road Chunk Type

1. Add to `Highway.ChunkType` enum
2. Add weight in `chunk_weights` dictionary
3. Handle in `_get_tile_variant()` for obstacle placement
4. Handle in `_generate_chunk_tiles()` for colors and special areas (ice triggers, bridge danger zones)

### Add a Pickup Type

1. Handle in `ScoreManager.register_pickup()` match block
2. Add corresponding method on Interceptor (e.g., `add_boost()`, `add_ammo()`)
3. Add visual color in `Spawner._spawn_pickup()` match block
4. Adjust drop weights in `Spawner._pick_pickup_type()`

---

## Project Structure

```text
res://
├── demo/                    # Boss defeat overlay scenes
├── scenes/                  # .tscn scene files
│   ├── enemies/             # Bunny, Rotor, Scav, Drone, bosses, civilians
│   ├── player/              # Interceptor
│   ├── ui/                  # HUD, GameOver, Garage, PauseMenu, Options, InputRemap, TopWeatherBorder, InterceptorInfo, About
│   ├── weapons/             # Bullet, Mine, EMPBlast, DroneBomb, ChainSwing, PoopWeapon, BabyBunnyBomb
│   └── world/               # Highway, Spawner, weather system
├── scripts/
│   ├── autoload/            # 11 singletons (GameManager, ScoreManager, AudioManager, Constants, ObjectPool, CameraShake, TransitionLayer, PackManager, SettingsManager, ScreenshotManager, PostProcessing)
│   ├── scenes/              # Scripts attached to scene nodes
│   │   ├── Game.gd          # Game root
│   │   ├── Main.gd          # Main menu
│   │   ├── enemies/         # Enemy base + subtypes (Bunny, Rotor, Scav, Sasquatch, Drone)
│   │   ├── player/          # Interceptor controller
│   │   ├── ui/              # HUD, menus, input remapping, options
│   │   ├── weapons/         # Bullet, Mine, EMP, DroneBomb, ChainSwing, PoopWeapon, BabyBunnyBomb
│   │   └── world/           # Highway, Spawner, WeatherSystem
│   ├── resources/           # WeaponData resource
│   ├── utils/               # Helpers.gd (sprite scaling utilities)
│   ├── check_bg.py          # Enemy sprite PNG alpha verifier
│   ├── check_coverage.py    # 100% unit/fuzz/Python coverage verifier
│   ├── check_deadcode.py    # Dead script, scene, and symbol scanner
│   ├── remove_bg.py         # Enemy sprite background removal utility
│   └── run_tests.gd         # Headless test runner
├── tests/                   # GUT + Python test suites
│   ├── test_helper.gd       # Audio bus setup, mock creation utilities
│   ├── unit/                # GUT unit tests (100% script coverage)
│   ├── integration/         # GUT integration tests
│   ├── fuzz/                # GUT fuzz tests (100% script coverage)
│   ├── regression/          # GUT regression tests
│   └── python/              # Python utility unit + fuzz tests
├── assets/                  # Sprites, audio, tilesets, environments
├── addons/gut/              # GUT plugin
├── docs/                    # Documentation
└── project.godot            # Project configuration
```

---

## Build & Export

### Export Presets

Configure in **Project → Export**:

| Platform | Preset | Notes |
|---|---|---|
| Linux | Linux/X11 | Primary dev target |
| Windows | Windows Desktop | Cross-compile from Linux/macOS |
| macOS | macOS | Native build |
| Web | HTML5 | For itch.io / game jams |

### Release Checklist

- [ ] All tests pass (`godot --headless -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gdir=res://tests/integration -ginclude_subdirs -gexit`)
- [ ] No editor warnings in Output panel
- [ ] Export runs on target platform
- [ ] Assets optimized (texture compression, audio VOC/OGG)
- [ ] Save file path works on target platform (`user://`)

---

## Roadmap Feature Status

Implemented foundations for roadmap items 11, 13, 14 and 15:

- Boss animation rig (`Enemy.AnimationLibrary` + `AnimationTree` state machine) with attack/enrage/phase hooks and animation events
- Themed UI with `NinePatchRect` panels and `StyleBoxFlat` focus/hover/pressed states
- Ten Interceptor skins with real boss, achievement and score unlock conditions
- Localization (`en`/`es`/`fr`/`de`), accessibility palettes/focus descriptions, and an optional `HTTPRequest` leaderboard with local fallback

All 17 features are individually toggleable through the canonical registry `Constants.ALL_FEATURE_KEYS` (defaults in `Constants.FEATURE_DEFAULTS`, older spellings migrated by `SettingsManager`) and exposed in **Options → Accessibility**, covered by GUT unit/fuzz tests plus `python3 scripts/check_coverage.py` and `python3 scripts/check_deadcode.py`.

Other roadmap items are owned by the parent branch; see `docs/roadmap.md` for their remaining checkboxes. See `docs/design.md` for the full game design specification.

---

## Troubleshooting

**GUT tests don't appear in the panel:**
- Verify test files are in `res://tests/unit/` and prefixed with `test_`
- Check GUT panel settings → Test Directory = `res://tests`
- Reload project after adding new test files

**Godot won't import the project:**
- Ensure Godot version is 4.6+ (check `project.godot` → `config/features`)
- Delete `.godot/` folder and re-import

**Autoload errors:**
- Check `project.godot` → `[autoload]` section has correct paths
- Autoloads are available globally - no need to `preload()` them

**Collision not working:**
- Verify `collision_layer` and `collision_mask` on both nodes
- Check that nodes are in the correct groups (`"player"`, `"enemy"`)
- Ensure CollisionShape2D has a valid shape assigned
