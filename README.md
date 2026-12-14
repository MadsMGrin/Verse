# Verse Script Repository

![Verse Version](https://img.shields.io/badge/Verse-v1%20Verified-brightgreen?style=for-the-badge)
![UEFN](https://img.shields.io/badge/UEFN-Ready-blue?style=for-the-badge)

A collection of easy-to-read, copy-paste-ready Verse scripts for UEFN / Fortnite Creative! 95% is created by me. The rest are extensions of scripts from creators.

> **Note:** As of **14/12/2026** and forward, **Gemini** will be assisting in creating and maintaining scripts in this repository.

---

## Quick Start (How to Use These Scripts)

1. Open your project in **UEFN** and open **Verse Explorer** (`Verse -> Verse Explorer`).
2. Right-click your project folder → **Add new Verse file to project**, and paste in any script from the catalog below.
3. Press `Ctrl + Shift + B` (**Build Verse Code**) — all scripts are verified to compile with **0 errors**.
4. Drag the newly compiled device from your **Content Browser** (`CreativeDevices`) into your level and wire up the `@editable` fields listed in the script's top comments.

Found a script broken by a new Fortnite update, or want a new system added? **[Open an Issue](../../issues/new/choose)**!

---

## Script Catalog

### Ability Scripts
| Script | What it does | Requirements |
|---|---|---|
| [double_life.verse](Ability%20Scripts/double_life.verse) | Revives a downed player with full HP/Shield a set number of times | `down_but_not_out_device` |
| [freeze_player.verse](Ability%20Scripts/freeze_player.verse) | Temporarily freezes damaged targets in stasis when holding an ability item | `conditional_button_device`, `timer_device`, `class_and_team_selector_device`, `hud_message_device` |
| [invisibility.verse](Ability%20Scripts/invisibility.verse) | Hides a player while they hold a specific keycard/item | `conditional_button_device` |
| [life_steal.verse](Ability%20Scripts/life_steal.verse) | Heals the attacker for the damage they deal | `class_and_team_selector_device` |
| [move_explosive_to_player.verse](Ability%20Scripts/move_explosive_to_player.verse) | Moves an explosive device to a player's viewpoint and detonates it | `signal_remote_manager_device`, `explosive_device` |
| [play_cinematic.verse](Ability%20Scripts/play_cinematic.verse) | Triggers a cinematic sequence from a signal remote | `signal_remote_manager_device`, `cinematic_sequence_device` |
| [play_sound.verse](Ability%20Scripts/play_sound.verse) | Plays an audio player device on signal remote activation | `signal_remote_manager_device`, `audio_player_device` |
| [timed_abilities.verse](Ability%20Scripts/timed_abilities.verse) | Activates a timed damage amplifier and reverts class when the timer ends | `conditional_button_device`, `timer_device`, `damage_amplifier_powerup_device`, `class_and_team_selector_device` |
| [underground_teleport.verse](Ability%20Scripts/underground_teleport.verse) | Teleports a player underground for 10s, then returns them to the surface | `signal_remote_manager_device`, `teleporter_device`, `trigger_device`, `class_and_team_selector_device` |

### Good To Know Scripts
| Script | What it does | Requirements |
|---|---|---|
| [ConvertingMaybeAgent.verse](Good%20To%20Know%20Scripts/ConvertingMaybeAgent.verse) | Shows how to unwrap `?agent` into `agent` safely | `elimination_manager_device`, `item_granter_device` |
| [rng.verse](Good%20To%20Know%20Scripts/rng.verse) | Weighted loot/rarity roller with Luck scaling and per-player Pity counter | Pure Verse (`button_device` for test example) |
| [number_formatter.verse](Good%20To%20Know%20Scripts/number_formatter.verse) | Formats numbers into `1.3K`, `4.5M`, ... up to `Vg` (`10^63`) or with commas (`1,250`) | Pure Verse (no devices needed) |
| [cooldown_manager.verse](Good%20To%20Know%20Scripts/cooldown_manager.verse) | Zero-loop per-player cooldown manager (`TryUse`, `IsOnCooldown`, `GetRemainingSeconds`) | Pure Verse (`button_device` for test example) |
| [match_state_machine.verse](Good%20To%20Know%20Scripts/match_state_machine.verse) | Enum-driven round loop (`WaitingForPlayers → Warmup → Playing → PostRound`) with early-end support | Pure Verse (optional `teleporter_device`) |

### Object Manipulation Scripts
| Script | What it does | Requirements |
|---|---|---|
| [object_follow_player.verse](Object%20Manipulation%20Scripts/object_follow_player.verse) | Smoothly moves a device/object to follow a player | `button_device`, `player_spawner_device` |
| [pet_follow_prop.verse](Object%20Manipulation%20Scripts/pet_follow_prop.verse) | Smooth hovering pet follow behind/beside a player using a **Creative Prop** | `creative_prop`, `button_device` |
| [pet_follow_scene_graph.verse](Object%20Manipulation%20Scripts/pet_follow_scene_graph.verse) | Runtime-spawned hovering pet follow using **Scene Graph** entities | Scene Graph, `button_device` |
| [hauling_controller.verse](Object%20Manipulation%20Scripts/hauling_controller.verse) | Pick up, carry, deliver, and respawn **Creative Props** | `creative_prop`, `button_device`, `mutator_zone_device` |
| [hauling_controller_scene_graph.verse](Object%20Manipulation%20Scripts/hauling_controller_scene_graph.verse) | Pick up, carry, deliver, and respawn **Scene Graph** entities | Scene Graph, `button_device`, `mutator_zone_device` |
| [area_unlock_gate.verse](Object%20Manipulation%20Scripts/area_unlock_gate.verse) | Per-player pay-to-unlock barrier gate with persistent save across sessions | Verse Persistence, `barrier_device`, `conditional_button_device` |
| [random_system.verse](Object%20Manipulation%20Scripts/random_system.verse) | Picks and plays 1 of 5 random cinematic events + timers | `conditional_button_device`, `cinematic_sequence_device`, `timer_device` |
| [random_teleporter.verse](Object%20Manipulation%20Scripts/random_teleporter.verse) | Teleports a player to a random teleporter from an array | `mutator_zone_device`, `teleporter_device` |
| [CrateSystem/](Object%20Manipulation%20Scripts/CrateSystem/README.md) | Modular crate reward system with waypoints (`GameManager`, `CrateController`, `CrateService`) | `button_device`, `beacon_device`, `item_granter_device` |

### Player Manipulation Scripts
| Script | What it does | Requirements |
|---|---|---|
| [get_closest_player.verse](Player%20Manipulation%20Scripts/get_closest_player.verse) | Finds the closest `fort_character` to a given position | Pure Verse |
| [instant_spawn.verse](Player%20Manipulation%20Scripts/instant_spawn.verse) | Instantly respawns an eliminated player at a custom coordinate | `elimination_manager_device` |
| [econ.verse](Player%20Manipulation%20Scripts/econ.verse) | Economy math toolkit: upgrade cost curves, bulk costs, payouts, stacked multipliers, UTC day helpers | Pure Verse |
| [daily.verse](Player%20Manipulation%20Scripts/daily.verse) | Persistent 3-a-day auto-rotating UTC daily challenges with progress & auto-claim | Verse Persistence (`button_device` for test example) |
| [daily_gift.verse](Player%20Manipulation%20Scripts/daily_gift.verse) | Persistent daily gift NPC with up to 7-day consecutive login streak rewards | Verse Persistence, `character_device` |
| [afk_income_zone.verse](Player%20Manipulation%20Scripts/afk_income_zone.verse) | Passive income while standing in an AFK zone with multiplier & optional Item Granter | `mutator_zone_device`, optional `item_granter_device` |
| [Persistence/](Player%20Manipulation%20Scripts/Persistence/) | Layered persistent player stats architecture (Repository / Service / Stats / DebugUtil) | Verse Persistence, `button_device` |

### UI Scripts
| Script | What it does | Requirements |
|---|---|---|
| [toasts.verse](UI%20Scripts/toasts.verse) | Per-player stacked toast notification banners (fade in/hold/fade out + queue) | Pure Verse UI (`button_device` for test example) |
| [floaters.verse](UI%20Scripts/floaters.verse) | Flicker-free floating popup text (`+50 Coins`) that drifts upward and fades out | Pure Verse UI (`button_device` for test example) |

---

## Social Links
[![youtube](https://img.shields.io/badge/youtube-FF0000?style=for-the-badge&logo=youtube&logoColor=white)](https://www.youtube.com/channel/UCpywA1oPJDbtSQcPtl_jkjQ/)

[![twitter](https://img.shields.io/badge/twitter-1DA1F2?style=for-the-badge&logo=twitter&logoColor=white)](https://twitter.com/GrinernCreates)

## Credits
Some of these scripts are inspiration and extensions from scripts of these creators:

- [@GraemeBull](https://www.youtube.com/@GraemeBull)
- [@MaestroShark](https://www.youtube.com/@MaestroShark)
- [@PiEqualsThree3](https://www.youtube.com/@piequalsthree3)
- [@WarforgeXP](https://www.youtube.com/@WarforgeXP)
