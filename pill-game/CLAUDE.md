# Project: Pill Dice (working title)

A first-person, 3D take on **Liar's Dice** played with colored pills instead of dice, set at a circular table in an old-style psychiatric ward. One human player versus a configurable number of CPU opponents. Built in **Godot 4.x** with **GDScript**.

---

## 1. Working with the human developer

- The developer is a **beginner** learning Godot. **Claude writes the code**, one component at a time; the developer tests each component in the editor before the next one starts. Favor small, readable steps over large drops of code.
- End every component with short, concrete test steps for the developer (what to open, what to press, what they should see).
- When you add or change code, **explain what it does and why** in plain language. Name the Godot concepts involved (nodes, scenes, signals, resources, `@export`, `@tool`, and so on).
- **All art assets are made by the human.** Never generate art. Use `res://icon.svg` and Godot primitive meshes (CapsuleMesh, CylinderMesh, BoxMesh) as placeholders.
- Before large refactors or new systems, briefly describe the plan and confirm it.
- If a design question is marked **TBD** below, ask rather than decide silently. You may suggest a default and make it configurable.

---

## 2. Core game concept

### Setting and presentation
- First-person view from the player's fixed seat at a round table in a run-down psychiatric ward.
- The player **cannot move**, only **look around** (yaw/pitch with limits).
- Characters (CPUs and background patients) are **2D sprites in a 3D world** that always face the camera, in the style of Paper Mario or the "seen through another's eyes" sections of Psychonauts 2.
- Each character uses **2 sprites** (TBD: e.g. front/back, or idle/action). Sprite selection must be swappable via data, not code edits.
- **Controller only.** No keyboard or mouse required for gameplay. All input goes through the Input Map, never raw device checks.

### Rules (Liar's Dice with pills)
- Every contender (player + CPUs) has a hidden set of pills. Each contender sees **only their own** pills.
- On their turn, a contender **raises the bid** (see bid shape below).
- **After every bid, each other contender answers it**, one at a time in turn order starting with the seat after the bidder: **"Seems Legit"** (pass) or **"LIAR!"** (challenge). The first to say "LIAR!" challenges. If everyone says "Seems Legit", the seat after the bidder makes the next bid.
- If the bid already claims every pill on the table and everyone said "Seems Legit", the next bidder may call "LIAR!" on their turn. The human player may instead still raise past the total (a guaranteed lie, so the others should call it). CPUs never bid past the total; they call "LIAR!" in that spot.
- On a challenge, all pills are revealed and counted. If the bid was true, the bidder wins the challenge; otherwise the challenger wins. **The winner scores points**; nobody loses pills or is knocked out.
- Scoring mode is configurable: 1 point per challenge, or (default) points equal to all pills on the table that round (3 players x 3 pills = 9 points).
- **Every round, all hands are re-rolled.** Hands start at 3 pills and grow by 1 (up to 5) each time the leading score passes a configurable threshold.
- The first contender to reach the point target (default 30, configurable) wins.
- **A bid is one count per color**, e.g. (Red, Blue, Green, Yellow) = (0, 2, 3, 0) means "at least 2 Blue and at least 3 Green on the table". There is no color ranking.
- **A valid raise** never lowers any color's count and raises at least one. A bid may claim more pills than are on the table; it is then always false.
- A bid is true only if **every** color meets its count.
- Optional **wild pill type** (off by default): each wild covers one missing pill of any color when a bid is checked. Bids never name wilds.
- Losing pills was removed on purpose (negative feedback). **Sanity** is meant to be the resource players must manage as hands and round values grow.

### Sanity (built; all numbers live in the RuleSet and ability .tres files)
- Every contender starts with **10 sanity** (max 10). Sanity can't go below 0 or above the max, and you can't spend sanity you don't have.
- **Regain at the end of each round:** the challenge winner +1, everyone else +2.
- **Abilities** (spent on your own bidding turn, before bidding; data Resources in `data/sanity/`, scripts in `core/sanity/`):
  - **Peek (3):** secretly look at one random pill of a chosen opponent. Only the peeker learns the color; others only see that a Peek happened.
  - **Re-roll (5):** re-roll all of your own pills.
  - **Swap (8):** swap your whole hand with a chosen opponent's hand.
- **Side effects** (thresholds and chances in the RuleSet):
  - Sanity **<= 4**: at the start of your bidding turn, each pill has a **25%** chance to change to a different color (a real change).
  - Sanity **<= 2**: **40%** chance to **black out** at the start of your bidding turn; the turn passes to the next seat.
  - Sanity **<= 2**: **10%** chance your answer to a bid is **forced** (both options become "Seems Legit", or both become "LIAR!").
- CPUs (placeholder logic in `CpuBrain`) sometimes Peek, only when they stay above the pill-change threshold. They obey forced answers.

---

## 3. Architecture principles (non-negotiable)

1. **Nothing hard-coded.** No magic numbers, colors, positions, counts, or file paths inside logic. Every tunable value is an `@export` variable or lives in a `Resource` (`.tres`) file.
2. **Positions are computed, never typed in.** Objects are arranged by layout components (see `PillGroup` and `TableSeating`) from parameters such as count, radius, and spacing. A designer should never need to enter coordinates for individual pills or seats.
3. **Logic is separate from visuals.**
   - `core/` holds pure game rules and state (no nodes, or minimal plain `RefCounted` classes). It must be testable without a 3D scene.
   - Scenes only **display** state and **forward input**. They react to signals from the game logic.
4. **Composition over inheritance.** Small reusable scenes and components, each with one job.
5. **Communicate with signals.** Avoid long `get_node("../../X")` paths. Use `@export` node references, signals, and groups. Use an autoload only when something is truly global (e.g. an `EventBus`), and keep it small.
6. **Data-driven content.** Pill types, CPU personalities, rule sets, sanity abilities, and side effects are all `Resource` subclasses with `class_name`, edited in the Inspector.
7. **Editor preview.** Layout components use `@tool` and property setters so changing a parameter in the Inspector immediately rearranges the result in the editor.
8. **Static typing everywhere** (`var count: int`, `-> void`, typed arrays) for clearer errors and autocompletion.

---

## 4. Key components

### `PillType` (Resource) — `data/pill_types/*.tres`
```gdscript
class_name PillType
extends Resource

@export var id: StringName
@export var display_name: String
@export var color: Color = Color.WHITE
@export var is_wild: bool = false
```
Adding a new pill color means creating a new `.tres` file. No code changes.

### `PillGroup` (Node3D, `@tool`) — `scenes/pills/pill_group.tscn`
Places a set of pills evenly around its own origin. **This is the only way pills get positioned.**

Exported parameters (each with a setter that calls `rebuild()`):
- `pill_count: int` — number of pills to spawn.
- `pill_scene: PackedScene` — the visual pill.
- `layout: Layout` — enum: `ROW`, `GRID`, `CIRCLE`, `SCATTER`.
- `spacing: float` — distance between pills (ROW/GRID).
- `radius: float` — ring radius (CIRCLE) or area radius (SCATTER).
- `columns: int` — for GRID.
- `scatter_seed: int` — deterministic scatter so layouts do not jump each rebuild.
- `pill_types: Array[PillType]` — the types to draw from.
- `assignment: Assignment` — enum: `RANDOM`, `IN_ORDER`, `FROM_DATA`.

Behavior:
- `rebuild()` frees existing pill children, then instantiates `pill_count` pills, positioned by the chosen layout and centered on the group's origin.
- Each pill gets its own material (or a shared cached material per `PillType`) colored from its `PillType`.
- `set_pills(types: Array[PillType])` lets game logic drive exactly which pills are shown (used with `FROM_DATA`).
- `set_hidden(hidden: bool)` shows pills face-down or covered (e.g. under a cup) for opponents.
- Works in the editor (`@tool`) and at runtime.

### `Pill` (scene) — `scenes/pills/pill.tscn`
A visual only: a `MeshInstance3D` (placeholder CapsuleMesh) with `apply_type(type: PillType)`. Holds no game logic.

### `TableSeating` (Node3D, `@tool`) — `scenes/table/table_seating.tscn`
Arranges `Seat` instances evenly around the table.
- `seat_count: int` (player + CPUs), `seat_radius: float`, `player_seat_index: int`.
- Each `Seat` holds: a character anchor (where the sprite stands), a `PillGroup` (pills in front of that seat, facing the table center), and a camera anchor for the player seat.
- Seats rotate to face the table center automatically.
- Table size is read from the table node or exported, never duplicated as a magic number.

### `BillboardCharacter` (scene) — `scenes/characters/billboard_character.tscn`
- `Sprite3D` with **Y-Billboard** so it stays upright and faces the camera.
- `@export var profile: CharacterProfile` (Resource holding the 2 textures, scale, offset, name).
- Sprite-switching logic (which of the 2 sprites to show) lives here and is driven by state or view angle, configurable via the profile.
- Used for both CPU opponents and background patients.

### `CpuProfile` (Resource) — `data/cpus/*.tres`
Personality parameters for CPU decisions, e.g. `bluff_chance`, `caution` (how likely to call "Liar"), `sanity_use_tendency`, and a `CharacterProfile` for visuals. Swapping a CPU's behavior means swapping its `.tres`.

### `GameConfig` (Resource) — `data/game_config.tres`
Top-level match settings: `cpu_count`, `starting_pills`, `available_pill_types`, `rules: RuleSet`, `cpu_profiles: Array[CpuProfile]`, starting sanity.

### `RuleSet` (Resource)
Raise rules, wild pill settings, pills lost per challenge. Read by the core logic only.

### Core logic — `core/`
- `Contender` (RefCounted): id, `pills: Array[PillType]`, sanity, `is_cpu`, profile.
- `Bid` (RefCounted): quantity, `PillType`, bidder.
- `MatchState` / `MatchController`: turn order, current bid, validates raises against the `RuleSet`, resolves challenges, removes pills, detects the winner. Emits signals such as `turn_started(contender)`, `bid_made(bid)`, `challenge_resolved(result)`, `contender_eliminated(contender)`, `match_won(contender)`.
- `CpuBrain`: decides bid or challenge from its own pills, the current bid, probability estimates, and its `CpuProfile`. Contains no node code.

### Input and camera
- Input Map actions (no raw buttons in code): `look_left`, `look_right`, `look_up`, `look_down`, `confirm`, `cancel`, `raise_quantity`, `lower_quantity`, `next_color`, `prev_color`, `call_liar`, `use_sanity`.
- The developer plays with a **PlayStation controller**: refer to buttons as X (Cross), O (Circle), Square, Triangle, not Xbox names.
- Defined so far: `ui_accept` also includes X (joypad button 0), so X presses the selected UI button. The Seems Legit / LIAR! buttons are selected and pressed like any other button (no dedicated X/O shortcuts, by the developer's choice).
- UI buttons that can't be used right now are disabled AND unfocusable (`focus_mode = FOCUS_NONE`), so the D-pad skips them.
- `SeatedCamera` (Camera3D script): yaw/pitch from the right stick, with exported speed, limits, start angle, and deadzone. It sits at the player seat's camera anchor.

### Sanity components
- `SanityAbility` (Resource, `core/data/sanity_ability.gd`): id, name, cost, needs_target, and `apply()`. Each ability is a subclass in `core/sanity/` with a `.tres` in `data/sanity/`, listed in `RuleSet.abilities`.
- Side effects are currently settings in `RuleSet` (thresholds and chances) applied by `MatchController`, which emits `pills_shifted`, `blacked_out` and `answer_forced`. Visual layers listen for these signals. A `SanitySideEffect` Resource can be split out later if more effects are added.

---

## 5. Folder structure

```
res://
├── CLAUDE.md
├── core/                 # pure game logic (no 3D)
│   └── data/             # Resource scripts: PillType, RuleSet, GameConfig
├── data/
│   ├── pill_types/       # PillType .tres files
│   ├── cpus/             # CpuProfile .tres files
│   ├── characters/       # CharacterProfile .tres files
│   ├── rules/            # RuleSet .tres files
│   └── game_config.tres
├── scenes/
│   ├── main/             # main.tscn, the ward room
│   ├── table/            # table, table_seating, seat
│   ├── pills/            # pill, pill_group
│   ├── characters/       # billboard_character
│   └── camera/           # seated_camera
├── ui/                   # bid HUD, controller prompts
├── tests/                # sandbox scenes that exercise core/ with print output
└── art/                  # human-made assets only
```

---

## 6. Conventions

- Files and folders in `snake_case`; classes in `PascalCase` with `class_name`.
- Signals in past tense (`bid_made`, `pill_lost`).
- Exported groups (`@export_group`) to keep the Inspector tidy.
- No `get_node()` with long relative paths; prefer `@export var x: NodeType` or `%UniqueName`.
- Every `@tool` script guards runtime-only code with `if Engine.is_editor_hint(): return` where needed.
- Comments explain *why*, aimed at a beginner reader.

---

## 7. Prototype milestones

1. **Table scene:** room placeholder, round table, lighting, `SeatedCamera` with controller look.
2. **`PillType` resources** (at least 4 colors) and **`PillGroup`** with all layouts previewing live in the editor.
3. **`TableSeating`:** set seat count in the Inspector and see seats, placeholder billboard CPUs, and a pill group in front of each seat.
4. **Core logic** (`Contender`, `Bid`, `MatchController`) driven from `GameConfig`, testable with print output.
5. **Connect logic to visuals:** player's pills visible, opponents' pills hidden; reveal on challenge.
6. **Controller HUD** for making bids and calling "Liar".
7. **`CpuBrain`** with at least two distinct `CpuProfile` personalities.
8. **Sanity stub:** value on each contender, one ability, one side effect.

Each milestone should run on its own before moving to the next.