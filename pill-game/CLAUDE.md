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
- Every contender starts with **6 sanity** (max 6). Sanity can't go below 0 or above the max, and you can't spend sanity you don't have.
- **Regain at the end of each round:** the challenge winner +1, everyone else +2.
- **Abilities** (spent on your own bidding turn, before bidding; data Resources in `data/sanity/`, scripts in `core/sanity/`):
  - **Peek (1):** secretly look at one random pill of a chosen opponent. Only the peeker learns the color; others only see that a Peek happened.
  - **Re-roll (2):** re-roll all of your own pills.
  - **Swap (3):** swap your whole hand with a chosen opponent's hand.
- **Side effects** (thresholds and chances in the RuleSet):
  - Sanity **<= 1** (first low threshold, `pill_change_threshold`): at the start of your bidding turn, each pill has a **25%** chance to change to a different color (a real change).
  - Sanity **<= 0** (second low threshold, `blackout_threshold`): **40%** chance to **black out** at the start of your bidding turn; the turn passes to the next seat.
  - Sanity **<= 0** (`forced_answer_threshold`): **10%** chance your answer to a bid is **forced** (both options become "Seems Legit", or both become "LIAR!").
- CPU Peek notice: when a CPU peeks, TableMatchView shows `cpu_peek_notice` ("An opponent peeked at someone else's pill.") instead of naming who peeked at whom; empty = the old detailed text. Other CPU abilities still use their own description.
- Player blackout (TableMatchView `_on_blacked_out`): the screen dips to `blackout_dip_color` (black) and back (`blackout_dip_in/hold/out_seconds`), then "You blacked out!" shows. `blackout_dip_enabled` off = just the notice. CPU blackouts only show the notice. The match isn't paused during the dip (the next seat's turn starts right away).
- Low-sanity screen edge (TableMatchView, player only): a light red glow (`Vignette` on its own CanvasLayer "LowSanityEdge", layer 0 under the HUD) at or below the first threshold (`low_sanity_edge_strength` 0.22), a bit stronger at or below the second (`critical_sanity_edge_strength` 0.38), fading away (`low_sanity_edge_fade_seconds`) once sanity is above both. Also `low_sanity_edge_enabled`, `low_sanity_edge_color`, inner/outer radius. `Vignette.fade_to(value)`.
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
A visual only: a `MeshInstance3D` (placeholder CapsuleMesh, radius 0.02 m, length 0.08 m; PillGroup `rest_height` 0.02 matches the radius so pills lie on the table; TableSeating `pill_spacing` 0.044 m center to center; CPU pills and cups are moved `cpu_cup_toward_player` 0.1 m toward the player camera; the player's own cup lifts only `player_cup_lift_height` 0.1 m at round end so it doesn't block the whiteboard) with `apply_type(type: PillType)`. Holds no game logic.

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
- X button hint (**turned off by the human**: `show_button_hint` defaults to false; code kept): `ButtonHint` (`scenes/highlight/button_hint.gd`, Sprite3D made by TableMatchView when `show_button_hint`, added next to it) shows the human's `assets/X_button_sprite.png` while something pickable is focused: above a CPU's head (looking at the CPU or its cup), above the player's own cup, and to the right of the raise button (`raise_button_hint_beside`; it would cover the bid counts if above). Billboard, drawn on top, `fixed_size` so it's the same size on screen at any distance (`hint_height` 0.08 = height as if 1 m away; `gap`). Hidden while a box / peek / bid edit / pause / game-over has the controller or outside the player's turn (`TableMatchView._can_show_hint`).
- Turn gate: `LookPicker.allowed` (Callable, checked every frame; false = focus cleared, nothing outlined or pickable). TableMatchView sets it to `_can_pick_things()` (player's bidding turn and no round-end sequence / game-over box) when `only_pick_on_players_turn` is on (default). So during CPU turns and while answering a bid, CPUs, cups and the raise button can't be looked at or picked.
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
  - Answering: when the player must answer, `AnswerPrompt` (`ui/hud/answer_prompt.tscn`) shows two buttons at the bottom: Square (`answer_seems_legit`, keyboard F) = "Seems Legit" (left), Triangle (`answer_liar`, keyboard R) = "LIAR!" (right). Under each is the CPUs' answer picture (`bubble_Legit.png` / `bubble_LIAR.png`). The buttons are drawn placeholders (white circle with the PlayStation shape) until button pictures are set (`seems_legit_icon` / `liar_icon`). Because the answers have their own buttons, X / O stay free: the player can look at pills or open a seat box while the prompt is up. Forced answers show the forced answer on both.
  - Score: `ScoreBox` (`ui/hud/score_box.tscn`, bottom right) shows "Score: N / points_to_win" for the player, updated on `points_scored` and new matches.
  - Turn marker: `TurnMarker` (`scenes/match/turn_marker.tscn`) is a red down-pointing triangle (drawn in code) bobbing over the head of the CPU whose turn it is to bid. After a CPU bids it stays over that CPU (above its bubble, `show_above`) while the others answer; hidden when the player bids.
  - Raise bubble: when a CPU bids, its SpeechBubble shows each pill color it raised (PillType.icon) with `assets/anteUp_arrow_sprite.png` (`raise_arrow_texture`, `raise_bubble_columns` per row), built into one picture and shrunk into the bubble (`SpeechBubble.show_picture_over`, `content_fit_px`). It stays until the next bid, the player's turn, or the end of the round.
  - Speech bubbles: `SpeechBubble` (`scenes/match/speech_bubble.tscn`, extends FaceCameraSprite) appears over a CPU's head only while it answers a bid: `assets/speech_bubble.png` with `bubble_thinking.png` inside while it decides (`MatchRunner.cpu_response_seconds`), then `bubble_Legit.png` (hides after `seems_legit_bubble_seconds`) or `bubble_LIAR.png` (stays until Continue). One per CPU, made by TableMatchView. While a CPU thinks, `CpuCharacter.show_thinking(true)` puts `assets/point_sprite.png` in front of its face, down and to the right (hand on chin; `point_offset`). A CPU that calls LIAR! runs `CpuCharacter.slam_fist(spot)`: `assets/fist_sprite.png` appears over the table edge in front of it (`fist_inset`, `fist_side_offset` on TableMatchView), shakes for `fist_shake_seconds`, drops onto the table (`fist_drop_seconds`, small bounce) and stays until Continue. CPUs on the player's right get the fist mirrored (`mirror_fist_on_right`). CPU decision time: `MatchRunner.cpu_response_seconds` (1.5). Size/placement: `bubble_height`, `gap_above_head`, `content_offset_px`.
  - Idle jitter: each `CpuCharacter` gives its Head sprite a small, soft random shake in `_process` (calls `super` so FaceCameraSprite still turns it). Every `idle_jitter_min_seconds`–`idle_jitter_max_seconds` (0.2–0.5, random) it picks a new random offset (up to `idle_jitter_distance` 0.01 m) and tilt (up to `idle_jitter_tilt_degrees` 1.5), and eases toward it (`idle_jitter_smoothing` 6). Each CPU has its own `RandomNumberGenerator` (randomized in `_ready`, with a random first wait), so no two heads move together. `idle_jitter_enabled` turns it off. The thinking hand is placed from the head's rest position, so it doesn't jitter.
  - Round end: every cup lifts and every pile shows its colors; `ContinueBox` (`ui/hud/continue_box.tscn`) in the screen center says who called LIAR!, whether the bid was true and who scored, plus "Continue (X)" ("New game (X)" after a match win; the new game starts behind a full-screen dip to white: `dip_color`, `dip_in_seconds`, `dip_hold_seconds`, `dip_out_seconds`). X lowers the cups, greys the CPU piles and starts the next round (or a new game, with new heads).
  - Round-end sequence (eat animation, built in stages): pressing Continue runs `RoundEndSequence` (`scenes/match/round_end_sequence.gd`, made by TableMatchView) before the next round / new game: `eat_start` → `shake` → `fly` → `eat_end` → `cups_fall`, then the next round. The challenge winner eats **every pill on the table** (rule from the human). Timings live in the `EatAnimation` resource `data/eat_animation.tres` (`scenes/match/eat_animation.gd`; TableMatchView `eat_animation`, `print_round_end_steps`). While it plays, `TableMatchView.is_round_end_playing()` is true: Continue, the prompt and SeatInteraction wait. Stage 1 (done): the sequence. Stage 2 (done): a CPU winner eats: `CpuCharacter.set_eating(true)` swaps to `eat_head_texture` (`assets/CPU/CPU_head_eat_sprite.png`, remembers its own head), every Pill jitters for `shake_seconds` (`shake_amount`, `shake_step_seconds`), then each pill (shuffled, `fly_stagger_seconds` apart) arcs (`fly_arc_height`) into `CpuCharacter.get_mouth_position()` (`eat_mouth_px` in the eat head picture) for `fly_to_mouth_share` of `fly_seconds`, dives `behind_head_depth` m behind the head (away from the camera) while shrinking to `end_scale`, and is hidden; `set_eating(false)` restores the own head. The next round's `set_pills` rebuilds fresh pills. A player winner still only waits in `fly` (stage 5). Stage 3 (done): `cups_fall` calls `Cup.drop(fall, shake_seconds, shake_amount, delay)` on every cup: falls with ease-in (`cup_fall_seconds`), one after another (`cup_fall_stagger_seconds`), then rattles side to side along its own x axis, shrinking to rest (`cup_land_shake_seconds`, `cup_land_shake_amount`). With the sequence disabled it uses the old smooth `set_lifted(false)`. Stage 4 (done): `PillTray` (group `pill_tray`) wraps each icon in a fixed-size holder and has `shake_icons()`, `shrink_icons()`, `pop_in()`; RoundEndSequence shakes the tray with the 3D shake (`tray_shake_amount_px`), shrinks it when the pills start flying (`tray_shrink_seconds`, `tray_shrink_stagger_seconds`), and `pop_in_tray()` (called by TableMatchView right after `next_round()`, or as the new-game white starts fading) pops the new icons in one by one (`tray_pop_seconds`, `tray_pop_stagger_seconds`, `tray_pop_overshoot`). Stage 5 (done): a player winner: the same flight, aimed at a point `player_below_camera` m below the camera and `player_in_front_of_camera` m toward the table (so pills leave the bottom of the screen), then on to `player_behind_camera` m behind it. Stage 6 (done): `VacuumEffect` (`scenes/match/vacuum_effect.gd`, made by RoundEndSequence) runs from `eat_start` until the last pill lands: `vacuum_rate` streaks/s appear `vacuum_radius_min`–`vacuum_radius_max` m from the eat point (pulled to the table's side by `vacuum_table_bias`), each a soft quad (`vacuum_streak_length` × `vacuum_streak_width`, `vacuum_color`) turned every frame to point at the target and face the camera, rushing in with ease-in over `vacuum_speck_seconds` while shrinking. Plain meshes and tweens, so it works in every renderer (no GPU attractors). `vacuum_enabled` turns it off. CPU bodies (built): `CpuBodyLook` resource `data/cpu_body_look.tres` (`scenes/characters/cpu_body_look.gd`, `CpuCharacter.body_look`). Stages DEFAULT (score < `larger_from_score` 16), LARGER (< `largest_from_score` 31), LARGEST, BURST (won the match: score >= RuleSet `points_to_win`, now 50 in `default_rules.tres`). Each non-burst stage has a body picture and a belt picture (`assets/CPU/body/<stage>/CPU_body_<stage>.png` and `_belts.png`); the belt is a child Sprite3D `belt_forward_offset` in front of the body. At LARGER the belt jitters lightly (`larger_shake_amount`, `larger_shake_step_seconds`), at LARGEST harder but within a small distance (`largest_shake_*`); the body stays still. BURST uses one picture (`assets/CPU/body/burst/CPU_body_burst_w_arms.png`) and no belt. Sprites are already drawn at their sizes, so nothing is scaled. Burst cloth: when a body switches to BURST, `CpuCharacter._burst_cloth()` spawns a `ClothBurst` (`scenes/characters/cloth_burst.gd`, added to the current scene, frees itself): `burst_cloth_count` white scraps (plain quads with a code-drawn edge line `burst_cloth_edge_color`/`burst_cloth_edge` so they show on white bodies; no art) fly out sideways/up/toward the camera from `burst_cloth_origin`, slowed by `burst_cloth_drag`, pulled by `burst_cloth_gravity`, always facing the camera while spinning (`burst_cloth_spin`) and flapping (`burst_cloth_flap_speed`), shrinking away at the end of their life (`burst_cloth_life_min/max`). All settings in the CpuBodyLook "Burst cloth" group; **`burst_cloth_enabled` turns it off**. `CpuCharacter.set_body_stage()/get_body_stage()`. RoundEndSequence `eat_end` calls `TableMatchView.update_body(winner)` so a CPU grows right after eating; every body is reset in `_on_round_started`. Game over (built): when the match is won, Continue shows the eat sequence (and burst), then a centered OptionBox (`game_over_title` "%s won the match!", `play_again_text`, `title_screen_text`). Play again runs the new-game dip; Title screen dips to white and loads the title screen; O reopens the box. While the box is up the camera stick is off (`SeatedCamera.look_enabled = false`) and the LookPicker is locked with its focus cleared, so nothing is outlined; both come back on Play again. BidEditor and SeatInteraction ignore X while `blocks_table_input()` is true (otherwise X on the raise button said "Wait for your turn" instead of reaching the box). Shown for a player win too (human hasn't specified player-win behavior). `TableMatchView.blocks_table_input()` (sequence playing or game-over box open) stops SeatInteraction.
  - Notices (your turn, not enough sanity, blackouts, pill shifts, CPU abilities) appear briefly above the prompt.
  - Sanity: the top-left `ResourceBar` shows the player's sanity (max from the RuleSet) and slides when it changes. It has at most 2 segments: what you keep, and (while an ability option is highlighted in a seat box) the cost about to be spent, pulsing in `preview_color` (`preview_amount`, fed by `SeatInteraction.ability_hovered`). Look: icon `assets/CPU/sanity_icon_sprite.png` (84 px), bar 380x34, sanity in red (`fill_color`), the cost about to be spent in white (`preview_color`). The icon shakes (`icon_shake`) by `sanity_shake_low` px at or below the RuleSet's `pill_change_threshold` and `sanity_shake_critical` px at or below `blackout_threshold` (TableMatchView).
  - MatchRunner in `main.tscn` no longer plays the player's seat or auto-continues.
- `OptionBox` (`ui/option_box/option_box.tscn`, its own scene): options stacked vertically; `menu_up`/`menu_down` move one at a time, repeating while held, **no wrap**; `select` (X) picks, `back` (O) or the Back option closes it.
- "Look at pills" (own cup) works: `Cup.set_lifted(true)` raises the cup, `SeatedCamera.focus_on(point)` turns to the pills and zooms to `focus_fov` (limits and stick ignored), and a box with only "Done" appears (`done_box_screen_point`). Done or O: cup lowers, `release_focus()` returns to the previous view and FOV, selection clears. "Peek at a pill" (CPU) reuses it: that CPU's cup lifts, the camera zooms with `peek_fov`, CPU pills are grey by default (TableSeating hides CPU pill groups). Peek order: `PillGroup.reveal_only(random index)` colors one pill under the cup, then the cup lifts; X/O (Done) lowers the cup and, once it's down, `restore_visibility()` greys it again. Only the player's peeks animate; CPU peeks never touch the table. During the peek the grey pills show TV static (`scenes/pills/pill_static.gdshader` via `Pill.set_static`; noise, flicker, scanlines and a slight wobble are shader uniforms); `restore_visibility()` turns it off. While zoomed in (look at pills or peek) the screen edges fade to black: `Vignette` (`ui/hud/vignette.gd` + `vignette.gdshader`, on its own CanvasLayer `vignette_layer` 0, under the HUD), fading in/out with the zoom (`darken_edges_when_zoomed`; `strength`, `inner_radius`, `outer_radius`, `fade_seconds`). Every pill shown in its color is colored glass (`scenes/pills/pill_glass.gdshader`, glass-marble look: deep body color with a little refracted see-through, a reflected horizon (lighter top, darker bottom, crisp line), lighter rim, two small sharp highlight dots); hidden pills stay flat grey. With TableMatchView, peeking spends sanity and shows the pill the match picked.
- Input actions: `select` (X / E), `back` (O / Esc / Q), `menu_up` / `menu_down` (left stick, D-pad, arrow keys).

- Tabletop picture (built): `TableTop` (`scenes/table/table_top.gd`, @tool, node `Table/TableTop` in main.tscn) is a flat disc mesh built in code that reads the parent CylinderMesh's `top_radius`/`height` and sits `lift` m above the top face. Planar UVs so the whole `texture` (default `assets/room_textures/ceiling.png`, the normal ceiling) spans the table once; `repeat`, `rotation_degrees_on_table`, `tint`, `roughness`, `pixels_crisp`, `segments`. Not touched by Sheriff Mode (human's rule). The cylinder's side keeps its plain material.

### Title screen (built, minimal)
`scenes/title/title_screen.tscn` (`TitleScreen`, `scenes/title/title_screen.gd`) is the project's main scene (`run/main_scene` in project.godot; was main.tscn). Built in code: background (`background_color`, optional `background_texture`), a logo (`logo_texture` = the human's `assets/title_icon.png`; see-through border trimmed, then scaled to fit `logo_max_size` 380 × 190 (`logo_whole_steps` off, so ~1.5x), Nearest; empty = `logo_placeholder_text`), under it a random CPU head (`show_cpu_head`; picked from `cpu_scene_path`'s `head_textures`, the same pool the table uses; trimmed, `head_scale` 2x, Nearest), then an OptionBox menu: Play (dip to white, then `change_scene_to_file(game_scene_path)` = main.tscn), Settings (opens the SettingsWindow in place of the menu) and Credits (an OptionBox whose title is `credits_body`, with one Go back option; X or O returns to the menu). Credits: game design and art Quintin Levy; music Kevin MacLeod (incompetech.com), "Killing Time" and "Carefree", CC BY 4.0 — keep that attribution (title, author, source, license name and link) whenever music changes. O keeps the menu open. While Settings or Credits is open the logo and head are hidden (`hide_art_in_submenus`) so the taller window fits; they come back with the menu. It fades in from white on open (`fade_in_on_open`). TableMatchView fades in from white at start (`fade_in_on_start`, `dip_out_seconds`), and the game-over "Title screen" option dips to white and loads `title_scene_path`. Scene links are file paths, not preloads, so the two scenes don't load each other.

### Pause menu and settings (built; settings not hooked to anything yet)
- Input action `pause` = Start (joypad button 6) in project.godot.
- `PauseMenu` (`ui/pause/pause_menu.gd`, made by TableMatchView on the HUD): Start opens an OptionBox "Paused": Go back / Settings / Quit to title (Go back first so it's the default). O, Go back or Start again closes it. Won't open while a seat box, peek/look, swap, the bid editor or the game-over box has the controller (`can_open`). While open the camera stick is off and the LookPicker locked (both restored on close), `blocks_table_input()` and `_ui_busy()` are true and the AnswerPrompt is blocked. The game itself is NOT paused (CPUs keep playing). Quit to title = `_go_to_title()` (dip to white).
- `SettingsWindow` (`ui/settings/settings_window.tscn/.gd`, UI_back box): Master Volume, Music Volume, SFX Volume (bars 0 = Off to 100%, `volume_step` 0.05 per left/right, repeating while held), Sheriff Mode (toggle, default Off; X or left/right; see Sheriff Mode below), Go back. Up/down picks a row; O closes. Used by the pause menu (closing returns to it) and by the title screen's Settings.
- Sound effects (built): `Sfx.play(node, &"id", pitch_scale = 1, volume_offset_db = 0)` (`ui/sfx/sfx.gd`, static) plays a sound from the `SfxLibrary` resource `data/sfx_library.tres` (`ui/sfx/sfx_library.gd`; each entry a `SfxSound`: stream, volume_db, pitch, pitch_variation ±). Volume = entry + linear_to_db(GameSettings.master_volume × sfx_volume); 0 = silent. Each play makes a one-shot AudioStreamPlayer under the root (survives scene changes, overlaps fine). Files: `assets/sfx/*.mp3` (human's). Events: `menu_move` (Click; OptionBox / SettingsWindow selection or value change, BidEditor color or count change), `menu_select` (Click at pitch 0.7; X in an OptionBox, SettingsWindow Sheriff/Go back, BidEditor confirm), `tray_pop` (Pop ±15%, each PillTray icon in `pop_in`), `eat_pop` (Pop −9 dB, 1.1 ±20%, each pill as it's eaten in RoundEndSequence `_fly_one`), `gulp` (after the last pill is eaten), `fist_thump` (Desk_thump −6 dB ≈ half as loud, when the LIAR fist lands), `burst` (Burst, when a CPU body becomes BURST), `peek_slide` (Slide at pitch 0.75, when the cup lifts to look at own pills or peek), `menu_back` (Click at pitch 0.7; O in an OptionBox, the SettingsWindow and the BidEditor), `pick_target` (Click; X on a highlighted CPU/cup in SeatInteraction or on the raise button in BidEditor), `grunt_legit` (Grunt at 1.25 ±10%; anyone saying Seems legit, in TableMatchView `_on_seems_legit_said`), `grunt_liar` (Grunt at 0.75 ±8%; anyone calling LIAR, in `_on_challenge_resolved`), `cup_land` (Desk_thump −16.5 dB ≈ 15% volume, 1.4 ±8%; each cup as it lands in `Cup.drop`).
- `GameSettings` (`ui/settings/game_settings.gd`): static vars `master_volume`, `music_volume`, `sfx_volume` (0..1), `sheriff_mode`; kept while scenes change, not saved to disk, not read by anything yet. Music (built): TableMatchView plays `music_stream` (default `assets/music/Killing_20Time.mp3`) on a loop (sets the stream's `loop`, so the .import setting doesn't matter) on an AudioStreamPlayer "Music" made in `_start_music()`, fading in over `music_fade_in_seconds` 1.5. Volume each frame = `music_volume_db` (-6) + linear_to_db(GameSettings.master_volume × music_volume); 0 = silent. Only in the game scene: the title screen has no music, and leaving the scene stops it. The SFX volume drives the sound effects (see Sound effects).

### Sheriff Mode (built)
Turned on/off in the SettingsWindow (`GameSettings.sheriff_mode`). When the settings window closes during play (`PauseMenu.settings_closed` → `TableMatchView._on_settings_closed`) and the setting differs from what's shown, the screen dips to `sheriff_dip_color` (black; `sheriff_dip_in/hold/out_seconds`), everything switches, and it fades back. The match state is not touched. Switched: every CPU head → `CpuCharacter.sheriff_head_texture` (`assets/CPU/CPU_head_sherriff_sprite.png`) via `set_sheriff(on)` (head priority: eat head > sheriff > own head; `set_head()` sets the own head, so new games keep the sheriff look; re-applied on every round start); room pictures → Room "Sheriff Mode pictures" group (`sheriff_floor_texture` / `sheriff_ceiling_texture` from `assets/room_textures/sherriff_alts/`; `sheriff_wall_forward_texture` = wall_front_sherriff.png, left/right/back = wall_other_sherriff.png (1500 × 400); an empty slot keeps the normal picture; `Room.set_sheriff(on)`, `sheriff_mode` export previews it in the editor); music → `sheriff_music_stream` (`assets/music/Carefree.mp3`, looping, from the start). If the game scene opens with Sheriff Mode already on (set on the title screen), it starts in the sheriff look with no dip. TableMatchView finds the Room as a sibling unless `room` is set.

### UI boxes (UI_back)
Every HUD box (OptionBox, ContinueBox, AnswerPrompt, ScoreBox, PillTray) uses the human's `assets/UI_back.png` (256 × 256, torn white paper) through one shared nine-slice `ui/ui_back_style.tres` (StyleBoxTexture, `texture_margin` 12 so the edges keep their size and the middle stretches to any box; content margins 14/10). Change that one file to restyle all boxes. ContinueBox and AnswerPrompt have `box_style` (empty = old flat box_color/border_color). Text on the boxes is black (`text_color`, OptionBox `title_color`); the OptionBox's chosen row is a dark bar (`selected_background` 0.12 grey) with white text. The sanity ResourceBar and floating notice text are not boxes and are unchanged.

### Camera HUD and bid sign (built; display only)
- `Camera3D/CameraHUD` (CanvasLayer under the camera, so it moves with the view): `ResourceBar` (`ui/hud/resource_bar.tscn`, top left: rounded bar with an icon on its left end, `value` / `max_value`, drawn in code) and `PillTray` (`ui/hud/pill_tray.tscn`, bottom left): shows a colored pill icon for each pill under the player's cup. It follows `seating` (TableSeating) → player seat's PillGroup and refreshes on `PillGroup.pills_rebuilt`; `show_pills(types)` can also be called directly.
- `BidSign` (`scenes/table/bid_sign.tscn`): a rounded "Raise the bid?" sign placed by TableSeating ("Bid sign" group) at the table's far edge, opposite the player, turning to face the camera. It has a Highlightable (outlines when looked at) but no action yet. The bid is shown on the `BidBoard` whiteboard (`scenes/table/bid_board.tscn` / `bid_board.gd`, group `bid_board`), its own node placed by TableSeating ("Bid board" group: `bid_board_scene`, `bid_board_distance` 1.45 m from the table center straight across from the player, a bit behind the CPUs; `bid_board_floor_y` -0.8 so its feet stand on the Room floor). It turns to face the camera. The picture `assets/white_board/white_board.png` (already says "Current Bid") is drawn in a SubViewport (`render_scale` 4) with one column per non-wild color (pill icon + count in `ink_color`) fitted into `writing_area` (pixels of the picture; leaves room below for the raise button). Size: `meters_per_pixel` 0.0082. The old "Current Bid" title box and dark pills box are gone. Raise button: `BidSign.button_texture` (default `assets/white_board/white_board_raise_button.png`, a 512x512 overlay drawn in whiteboard coordinates) is cropped to its visible pixels, blown up `button_upscale` (4) times with hard pixel edges and drawn with linear filtering at `meters_per_pixel / button_upscale` (the same way the whiteboard is drawn, so it isn't blurry), any see-through inside filled with `button_fill_color` (so the look-at outline only rings it; the outline is a red, #EA3535, set on its Highlightable in `bid_sign.tscn`), and TableSeating sticks the sign onto the whiteboard with `BidBoard.place_on_board(sign, button_center_px)` (same `meters_per_pixel`, 1 cm in front, `face_camera` off so it turns with the board). While editing, the picture is hidden and the board shows "Confirm" + the X button picture over "Cancel" + the O button picture, in `ink_color` (`confirm_word`, `cancel_word`, `confirm_icon` = `assets/X_button_sprite.png`, `cancel_icon` = `assets/O_button_sprite.png`, `icon_scale`, `icon_gap`, `board_text_height`; words right-aligned, pictures in one column, laid out once the labels know their width). Without both icons it falls back to `confirm_text`. With `button_texture` empty, the old drawn sign on the table comes back (`bid_sign_inset`, `bid_sign_height`). `set_counts(counts)` shows a bid; nothing calls it yet (all 0). `BidEditor` (`scenes/interaction/bid_editor.gd`, node in `main.tscn`): select the sign (X) to zoom in (`zoom_fov` 44, `aim_between`), the sign switches to "Confirm (X) / Cancel (O)" (`BidSign.set_confirm_mode`), the board shows frames (light grey; selected = red, `selected_frame_color`), with small dark step triangles above and below the selected frame (`step_marker_shape` Triangle by default, or Rectangle; `step_marker_size`, `step_marker_gap`, `step_marker_color`). The lower marker turns `step_marker_disabled_color` (grey) when the count is at its floor (`BidBoard.set_min_counts`, which BidEditor sets to the counts when editing started). Markers keep their space when hidden, so nothing shifts. `menu_left`/`menu_right` pick a color (no wrap), `menu_up`/`menu_down` change its count (floor = the count when editing started, like the 2D screen), both repeating while held. X places the bid through TableMatchView (stays open if illegal) and emits `bid_confirmed(counts)`; O reverts. Either returns the camera.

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
- Room (`scenes/room/room.tscn`, `Room` in `scenes/room/room.gd`, `@tool`, instanced in `main.tscn`): a dark grey box (12 × 3.2 × 12 m, `wall_color` 0.4) seen from inside (`BoxMesh` with `flip_faces`) around the play area, plus an OmniLight near the ceiling and a small glowing ceiling panel. Size, floor height (-0.8, below the CPUs), wall color/roughness, light color/energy/shadows are exports. Shadows are off by default because the flat sprites cast large rectangle shadows on the walls. Surface pictures (group "Surface pictures", all made by the human in `assets/room_textures/`): each is a QuadMesh 2 mm inside the box, stretched over the whole surface (`_add_surfaces`, `_make_surface`). `floor_texture` (floor.png, 1500 × 1500; picture top = far side, behind the CPUs), `ceiling_texture` (ceiling.png, 1500 × 1500; upright when leaning back from the seat, picture top above/behind the player), `wall_forward_texture` (wall_forward.png, 1500 × 400, the wall behind the CPUs and whiteboard), `wall_left_texture` / `wall_right_texture` / `wall_back_texture` (all wall_other.png). Walls read left-to-right as seen from inside the room. Tints: `floor_tint`, `ceiling_tint`, `walls_tint`; `surface_pixels_crisp` picks Nearest vs Linear. An empty texture leaves the plain box color there. `assets/room_textures/sherriff_alts/` is for later; not used. Dust: a GPUParticles3D ("Dust", built in code) of soft specks drifting down through a box around the table (`dust_enabled`, `dust_amount`, `dust_area`, `dust_fall_speed`, `dust_drift`, `dust_size`, `dust_color`); pre-filled so the air is dusty from the start. **Dust and fog are both turned off for now** (`dust_enabled` / `fog_enabled` default to false); flip them back on in the Room node or the script. Fog: a GPUParticles3D ("Fog", built in code) of large soft billboard puffs in a ring along the walls (ring emitter between `fog_inner_radius` 2.6 and `fog_outer_radius` 5.6, up to `fog_height` 2.6, 450 puffs of 3 m), slowly drifting and rotating, fading in and out over `fog_puff_seconds`. Other exports: `fog_enabled`, `fog_amount`, `fog_puff_size`, `fog_color` (0.55 grey, alpha 0.6 = thickness of one puff; keep it a little lighter than the walls), `fog_drift`, `fog_soft_edges` (proximity fade; off by default because it hides the fog in the Compatibility renderer).
- CPU (`scenes/cpu.tscn`, `CpuCharacter` in `scenes/characters/cpu_character.gd`, extends FaceCameraSprite): the root Sprite3D is the shared body (`assets/CPU/CPU_body_sprite.png`), child `Head` Sprite3D 0.01 m in front. Heads (`head_textures`): normal, puffy, smile, vertical (`assets/CPU/`) and `assets/CPU_head_sad_sprite.png`. `CPU_head_eat_sprite.png`, `CPU_head_glasses_sprite.png` and `CPU_head_beard_sprite.png` are deliberately left out of the random pool (reserved for later). TableSeating stands each CPU so the bottom of its sprite meets the bottom of the table (`character_feet_at_table_bottom`, `character_feet_offset`, default -0.3 m so they sit lower; turn it off to use `character_height`). `TableSeating.randomize_heads()` gives each CPU a different random head at game start (call it again for a new game). Body and head each have a Highlightable (outline color for everything: `Highlightable.outline_color`, #FFF7AB pale yellow); `Seat.get_highlightables()` searches recursively, so head, body and cup outline together.
- Cup: `assets/game_cup_sprite.png` (Cup default; `whiten` now 0).
- Outline shader comes in two variants sharing `sprite_outline.gdshaderinc`: smooth (`sprite_outline.gdshader`) and pixel-art (`sprite_outline_nearest.gdshader`, picked when the sprite's texture_filter is Nearest).
