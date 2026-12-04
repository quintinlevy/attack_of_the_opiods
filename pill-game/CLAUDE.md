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
Adding a new pill color means creating a new `.tres` file. No code changes. Each PillType can have an `icon` (Texture2D, e.g. `assets/pill_icons/red_pill_sprite.png`) used by the bid board and the pill tray (`PillTray.make_pill_icon`, sizes `pill_picture_size`); without one they draw a rounded bar in `color`.

### `PillGroup` (Node3D, `@tool`) — `scenes/pills/pill_group.gd` (built; script-only node, created by TableSeating)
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

### `TableSeating` (Node3D, `@tool`) — `scenes/table/table_seating.gd` (built; node in `main.tscn`, generates `Seat` children)
Arranges `Seat` instances evenly around the table.
- `seat_count: int` (player + CPUs), `seat_radius: float`, `player_seat_index: int`.
- Each `Seat` holds: a character anchor (where the sprite stands), a `PillGroup` (pills in front of that seat, facing the table center), and a camera anchor for the player seat.
- Each `Seat` also gets a `Cup` (`scenes/table/cup.gd`, an upright Sprite3D) standing between its pills and the player's camera, so the player can't see anyone's pills, their own included. The pile and its cup both turn to face the player's seat. Placeholder art: the Godot icon shifted to white (`whiten`). Peeking and swapping act on the cups (see "Selecting a seat").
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

### `MatchRunner` (Node) — `scenes/match/match_runner.gd` (built; used by `ui/play_test.tscn` and `main.tscn`)
- Owns the `MatchController`, plays the CPUs (with `cpu_think_seconds` / `cpu_response_seconds` pauses) and takes the player's actions (`player_bid`, `player_use_ability`, `player_seems_legit`, `player_call_liar`, `next_round`). Forced answers are applied here.
- Screens never play CPUs or reach into match flow themselves: they connect to `match_started(controller)` (emitted before round 1) and then listen to the controller's signals.
- Debug exports: `cpu_plays_for_player`, `auto_next_round_seconds`, `print_events` (main.tscn uses all three until the 3D table shows the match).

### Looking at things — `scenes/highlight/` (built)
- `LookPicker` (under the player's Camera3D in `main.tscn`) picks the `Highlightable` closest to the center of view within `aim_cone_degrees` (plus the object's own size). No colliders or raycasts. `focused` / `focus_changed` tell other systems what the player is looking at (for future peek/swap targeting). Looking at a CPU or its cup outlines both (`get_group`, via `Seat.get_highlightables()`).
- `Highlightable` is a child node of a Sprite3D (in `cpu.tscn`; each `Cup` adds its own at runtime). It replaces the sprite's material with `sprite_outline.gdshader`, which grows the quad by the outline width so the outline is never clipped, and draws a white outline when focused.
- `ui/crosshair.gd`: center dot, under `HUD` (CanvasLayer) in `main.tscn`.

### Selecting a seat — option boxes (built; options have no effect yet)
- `SeatInteraction` (`scenes/interaction/seat_interaction.gd`, node in `main.tscn`): press `select` (X) while the LookPicker focuses a CPU or cup. A CPU's cup counts as that CPU (`Highlightable.seat`, `Seat.get_highlightables()`).
  - CPU: box beside the CPU with "Peek at a pill (cost)", "Swap pill cups (cost)", "Back".
  - With TableMatchView, the box has a title line above the options with that seat's score: "CPU 1: 9 / 30 points" (`score_text`; `OptionBox.open(options, title)`).
  - Player's own cup: box centered over it with "Reroll all pills (cost)", "Look at pills", "Back".
  - Costs come from the ability .tres files (by ability `id`). Texts are exports.
  - While open: camera stick disabled (`SeatedCamera.look_enabled`), focus locked (`LookPicker.locked`), the whole seat stays outlined. Emits `option_chosen(seat, id)` for non-Back picks (nothing listens yet).
- "Swap pill cups" (CPU) works: `SeatInteraction.swap_piles(player_seat, cpu_seat)` hides both pill groups, `Cup.slide_to(other cup's spot)` slides each cup to the other's spot (`slide_seconds`, `slide_arc_height`), then the piles trade colors (`PillGroup.get_types()` / `set_pills()`, so the PillTray updates), `Cup.snap_home()` jumps both cups back, and after `swap_reveal_delay` the piles show again (CPU pile stays grey). Input is blocked while it plays. Only the player's swaps animate. With TableMatchView the trade is the match's own swap (sanity spent); `option_chosen(seat, &"swap")` fires when done.
- **Game loop on the 3D table** (`TableMatchView`, `scenes/match/table_match_view.gd`, node in `main.tscn`): connects `MatchRunner` to the table and HUD. Contender 0 (player) sits at TableSeating's player seat, contender k k seats further round (`seat_for` / `contender_for`).
  - Pills: every seat's PillGroup follows its contender's hand (round start, abilities, pill shifts); the PillTray follows the player's group.
  - Bidding: the BidEditor opens only on the player's turn; X places the bid (`player_bid`), an illegal bid shows why and stays in the editor. The board shows the current bid (`bid_made`), zeros at round start.
  - Abilities: SeatInteraction's Peek / Swap / Reroll go through the match (`use_ability`): only on your turn with enough sanity, else a notice says why. The peeked pill is the one the match picked. Reroll has no animation.
  - Answering: when the player must answer, `AnswerPrompt` (`ui/hud/answer_prompt.tscn`) shows two buttons at the bottom: X = "LIAR!", O = "Seems Legit" (actions, texts and button pictures are exports: `assets/X_button_sprite.png` / `assets/O_button_sprite.png`; with no picture a placeholder circle with the glyph is drawn). Forced answers show the forced text on both. It reads input in `_input` but waits while a seat box / bid editor is busy.
  - Turn marker: `TurnMarker` (`scenes/match/turn_marker.tscn`) is a red down-pointing triangle (drawn in code) bobbing over the head of the CPU whose turn it is to bid. After a CPU bids it stays over that CPU (above its bubble, `show_above`) while the others answer; hidden when the player bids.
  - Raise bubble: when a CPU bids, its SpeechBubble shows each pill color it raised (PillType.icon) with `assets/anteUp_arrow_sprite.png` (`raise_arrow_texture`, `raise_bubble_columns` per row), built into one picture and shrunk into the bubble (`SpeechBubble.show_picture_over`, `content_fit_px`). It stays until the next bid, the player's turn, or the end of the round.
  - Speech bubbles: `SpeechBubble` (`scenes/match/speech_bubble.tscn`, extends FaceCameraSprite) appears over a CPU's head only while it answers a bid: `assets/speech_bubble.png` with `bubble_thinking.png` inside while it decides (`MatchRunner.cpu_response_seconds`), then `bubble_Legit.png` (hides after `seems_legit_bubble_seconds`) or `bubble_LIAR.png` (stays until Continue). One per CPU, made by TableMatchView. While a CPU thinks, `CpuCharacter.show_thinking(true)` puts `assets/point_sprite.png` in front of its face, down and to the right (hand on chin; `point_offset`). A CPU that calls LIAR! runs `CpuCharacter.slam_fist(spot)`: `assets/fist_sprite.png` appears over the table edge in front of it (`fist_inset`, `fist_side_offset` on TableMatchView), shakes for `fist_shake_seconds`, drops onto the table (`fist_drop_seconds`, small bounce) and stays until Continue. CPUs on the player's right get the fist mirrored (`mirror_fist_on_right`). CPU decision time: `MatchRunner.cpu_response_seconds` (1.5). Size/placement: `bubble_height`, `gap_above_head`, `content_offset_px`.
  - Round end: every cup lifts and every pile shows its colors; `ContinueBox` (`ui/hud/continue_box.tscn`) in the screen center says who called LIAR!, whether the bid was true and who scored, plus "Continue (X)" ("New game (X)" after a match win). X lowers the cups, greys the CPU piles and starts the next round (or a new game, with new heads).
  - Notices (your turn, not enough sanity, blackouts, pill shifts, CPU abilities) appear briefly above the prompt.
  - Sanity: the top-left `ResourceBar` shows the player's sanity (max from the RuleSet) and slides when it changes. It has at most 2 segments: what you keep, and (while an ability option is highlighted in a seat box) the cost about to be spent, pulsing in `preview_color` (`preview_amount`, fed by `SeatInteraction.ability_hovered`). Look: icon `assets/CPU/sanity_icon_sprite.png` (84 px), bar 380x34, sanity in red (`fill_color`), the cost about to be spent in white (`preview_color`). The icon shakes (`icon_shake`) by `sanity_shake_low` px at or below the RuleSet's `pill_change_threshold` and `sanity_shake_critical` px at or below `blackout_threshold` (TableMatchView).
  - MatchRunner in `main.tscn` no longer plays the player's seat or auto-continues.
- `OptionBox` (`ui/option_box/option_box.tscn`, its own scene): options stacked vertically; `menu_up`/`menu_down` move one at a time, repeating while held, **no wrap**; `select` (X) picks, `back` (O) or the Back option closes it.
- "Look at pills" (own cup) works: `Cup.set_lifted(true)` raises the cup, `SeatedCamera.focus_on(point)` turns to the pills and zooms to `focus_fov` (limits and stick ignored), and a box with only "Done" appears (`done_box_screen_point`). Done or O: cup lowers, `release_focus()` returns to the previous view and FOV, selection clears. "Peek at a pill" (CPU) reuses it: that CPU's cup lifts, the camera zooms with `peek_fov`, CPU pills are grey by default (TableSeating hides CPU pill groups). Peek order: `PillGroup.reveal_only(random index)` colors one pill under the cup, then the cup lifts; X/O (Done) lowers the cup and, once it's down, `restore_visibility()` greys it again. Only the player's peeks animate; CPU peeks never touch the table. During the peek the grey pills show TV static (`scenes/pills/pill_static.gdshader` via `Pill.set_static`; noise, flicker, scanlines and a slight wobble are shader uniforms); `restore_visibility()` turns it off. Every pill shown in its color is colored glass (`scenes/pills/pill_glass.gdshader`, glass-marble look: deep body color with a little refracted see-through, a reflected horizon (lighter top, darker bottom, crisp line), lighter rim, two small sharp highlight dots); hidden pills stay flat grey. With TableMatchView, peeking spends sanity and shows the pill the match picked.
- Input actions: `select` (X / E), `back` (O / Esc / Q), `menu_up` / `menu_down` (left stick, D-pad, arrow keys).

### Camera HUD and bid sign (built; display only)
- `Camera3D/CameraHUD` (CanvasLayer under the camera, so it moves with the view): `ResourceBar` (`ui/hud/resource_bar.tscn`, top left: rounded bar with an icon on its left end, `value` / `max_value`, drawn in code) and `PillTray` (`ui/hud/pill_tray.tscn`, bottom left): shows a colored pill icon for each pill under the player's cup. It follows `seating` (TableSeating) → player seat's PillGroup and refreshes on `PillGroup.pills_rebuilt`; `show_pills(types)` can also be called directly.
- `BidSign` (`scenes/table/bid_sign.tscn`): a rounded "Raise the bid?" sign placed by TableSeating ("Bid sign" group) at the table's far edge, opposite the player, turning to face the camera. It has a Highlightable (outlines when looked at) but no action yet. Above it (child node in `bid_sign.tscn`) is the `BidBoard` (`scenes/table/bid_board.gd`): a "Current Bid" title box and a box with one pill icon + count per non-wild color from the config, built as 2D controls in a SubViewport shown on a Sprite3D (`render_scale` for sharpness). `set_counts(counts)` shows a bid; nothing calls it yet (all 0). `BidEditor` (`scenes/interaction/bid_editor.gd`, node in `main.tscn`): select the sign (X) to zoom in (`zoom_fov` 36, `aim_between`), the sign switches to "Confirm (X) / Cancel (O)" (`BidSign.set_confirm_mode`), the board shows frames (dark grey; selected = yellowish white). `menu_left`/`menu_right` pick a color (no wrap), `menu_up`/`menu_down` change its count (floor = the count when editing started, like the 2D screen), both repeating while held. X places the bid through TableMatchView (stays open if illegal) and emits `bid_confirmed(counts)`; O reverts. Either returns the camera.

### Input and camera
- Input Map actions (no raw buttons in code): `look_left`, `look_right`, `look_up`, `look_down`, `confirm`, `cancel`, `raise_quantity`, `lower_quantity`, `next_color`, `prev_color`, `call_liar`, `use_sanity`.
- The developer plays with a **PlayStation controller**: refer to buttons as X (Cross), O (Circle), Square, Triangle, not Xbox names.
- `look_left/right/up/down` = LEFT stick (keyboard J/L/I/K for testing), read by `SeatedCamera` (`scenes/camera/seated_camera.gd`, attached to the Camera3D in `main.tscn`).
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

### Art (pixel art, Nearest filtering)
- Room (`scenes/room/room.tscn`, `Room` in `scenes/room/room.gd`, `@tool`, instanced in `main.tscn`): a white box (12 × 3.2 × 12 m) seen from inside (`BoxMesh` with `flip_faces`) around the play area, plus an OmniLight near the ceiling and a small glowing ceiling panel. Size, floor height (-0.8, below the CPUs), wall color/roughness, light color/energy/shadows are exports. Shadows are off by default because the flat sprites cast large rectangle shadows on the walls.
- CPU (`scenes/cpu.tscn`, `CpuCharacter` in `scenes/characters/cpu_character.gd`, extends FaceCameraSprite): the root Sprite3D is the shared body (`assets/CPU/CPU_body_sprite.png`), child `Head` Sprite3D 0.01 m in front. Heads (`head_textures`): normal, beard, puffy, smile (`assets/CPU/`) and `assets/CPU_head_sad_sprite.png`. `CPU_head_eat_sprite.png` and `CPU_head_glasses_sprite.png` are deliberately left out of the random pool (reserved for later). TableSeating stands each CPU so the bottom of its sprite meets the bottom of the table (`character_feet_at_table_bottom`, `character_feet_offset`, default -0.3 m so they sit lower; turn it off to use `character_height`). `TableSeating.randomize_heads()` gives each CPU a different random head at game start (call it again for a new game). Body and head each have a Highlightable; `Seat.get_highlightables()` searches recursively, so head, body and cup outline together.
- Cup: `assets/game_cup_sprite.png` (Cup default; `whiten` now 0).
- Outline shader comes in two variants sharing `sprite_outline.gdshaderinc`: smooth (`sprite_outline.gdshader`) and pixel-art (`sprite_outline_nearest.gdshader`, picked when the sprite's texture_filter is Nearest).
