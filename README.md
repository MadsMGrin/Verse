# UEFN Verse Open-Source Scripts

Clean, multiplayer-safe, drop-in Verse scripts for Unreal Editor for Fortnite (UEFN) — organized by gameplay domain so anyone new to UEFN or Verse can find what they need in seconds, follow the setup guide, and ship.

Created by **@GrinernCreates** (Discord: `@Grinern` | YouTube & X: `@GrinernCreates`) • Licensed under [MIT](LICENSE).

[![Discord](https://img.shields.io/badge/Discord-Join%20Community-5865F2?style=for-the-badge&logo=discord&logoColor=white)](https://discord.gg/kr7xzJjkQP)
[![Patreon](https://img.shields.io/badge/Patreon-Support%20Creator-FF424D?style=for-the-badge&logo=patreon&logoColor=white)](https://www.patreon.com/cw/GrinernCreates)

---

## Quick Start (60 Seconds)

1. Browse the **Folder Map** or **Script Catalog** below and copy any `.verse` file into your UEFN project's `Content/` folder (or drop the entire repo in — all folder & symbol names are collision-free).
2. Read the subfolder's `README.md` (or the `UEFN Setup:` block at the top of the file) for required devices, wiring steps, `@editable` options, and copy-paste Verse examples.
3. In UEFN: **Verse -> Build Verse Code**, drag the generated Creative Device into your island, and assign the `@editable` fields in the Details panel.

> **Scene Graph scripts** (`*_scene_graph.verse`) require **Experimental -> Scene Graph** enabled in your UEFN Project Settings. If your project does not use Scene Graph, skip those two files when copying the repo.
>
> **Verse Persistence cap**: UEFN limits each project to **6** module-scoped persistent `weak_map` variables. Six scripts in this repo declare their own persistent `weak_map` (`area_unlock_gate`, `daily_challenges`, `daily_gift`, `one_time_code_redeemer`, `persistence/`, and `systems/obby_parkour/`). Copy only the persistent scripts you use — or merge them into one shared persistable record — to preserve your remaining slots.

---

## Folder Map

Every folder includes its own detailed `README.md` with wiring checklists, `@editable` reference tables, and copy-paste Verse snippets:

| Folder | Guide | What's Inside |
| --- | --- | --- |
| [`systems/`](systems/README.md) | [Read Guide →](systems/README.md) | Complete copy-paste plug-and-play systems — Crate Pickup v2, Hardpoint/KOTH Capture, Obby/Parkour Speedrun & Mystery Box / Gacha (4 systems) |
| [`combat_and_abilities/`](combat_and_abilities/README.md) | [Read Guide →](combat_and_abilities/README.md) | Active abilities, dashes, lifesteal, freeze-on-hit, auto-revive, spawn immunity & timed buffs (9 scripts) |
| [`economy_and_progression/`](economy_and_progression/README.md) | [Read Guide →](economy_and_progression/README.md) | AFK income, persistent area gates, daily quests & gifts, economy math, promo codes & [modular persistence](economy_and_progression/persistence/README.md) (9 files) |
| [`game_flow_and_rounds/`](game_flow_and_rounds/README.md) | [Read Guide →](game_flow_and_rounds/README.md) | Match state machine, countdown clock, leaderboards, team balancer, streaks & random events (6 scripts) |
| [`players_and_lifecycle/`](players_and_lifecycle/README.md) | [Read Guide →](players_and_lifecycle/README.md) | Player lifecycle hub, AFK/idle detector, instant respawn, spatial targeting & stat modifier stacks (5 scripts) |
| [`props_and_companions/`](props_and_companions/README.md) | [Read Guide →](props_and_companions/README.md) | Prop pose animator, hauling & floating pets (Creative Prop + Scene Graph versions) (6 scripts) |
| [`world_and_interactions/`](world_and_interactions/README.md) | [Read Guide →](world_and_interactions/README.md) | Loot crates with waypoints, proximity detector, random teleporter & audiovisual FX cue bundles (4 scripts) |
| [`ui_hud/`](ui_hud/README.md) | [Read Guide →](ui_hud/README.md) | Pure-Verse HUD widgets — floating combat text, animated progress bars & queued toasts (3 scripts) |
| [`core_utilities/`](core_utilities/README.md) | [Read Guide →](core_utilities/README.md) | Zero-device building blocks — cooldown manager, number formatter & weighted RNG with luck/pity (3 scripts) |
| [`starters/`](starters/README.md) | [Read Guide →](starters/README.md) | Minimal Creative Device template & beginner `?agent` unwrapping reference (2 scripts) |

---

## Complete Script Catalog

### [`systems/`](systems/README.md) — Complete Plug-and-Play Systems (1-Folder Copy-Paste)
| Folder / File | What It Does | Devices Needed |
| --- | --- | --- |
| [`systems/crate_pickup_v2/crate_pickup_v2.verse`](systems/crate_pickup_v2/crate_pickup_v2.verse) | Global-shared or per-player loot crates with weighted loot pools, key/cost locks, auto-snapped waypoints, FX & respawns | Button, Item Granter *(+ optional Beacon, Prop, Cost Checker, FX)* |
| [`systems/koth_capture/koth_capture_system.verse`](systems/koth_capture/koth_capture_system.verse) | Rotating Hardpoint & Domination capture director with contested pause, rising Flag Props, team scoring & built-in HUD | 1+ Center Prop or Beacon *(+ optional Flag Prop, Triggers, Audio)* |
| [`systems/obby_parkour/obby_parkour_system.verse`](systems/obby_parkour/obby_parkour_system.verse) | Anti-skip parkour/obby checkpoint & speedrun system with instant fall/elim respawn, persistent Personal Bests, splits & built-in HUD | Checkpoint Zones/Triggers *(+ optional Fall Zones, Markers, Buttons)* |
| [`systems/mystery_box/mystery_box_system.verse`](systems/mystery_box/mystery_box_system.verse) | Multi-box Mystery Box / Egg Hatcher with prop shake animation, weighted drops, luck scaling, pity guarantee & rarity reveal HUD | Button, 2+ Item Granters *(+ optional Box Prop, Cost Checker, FX)* |

### [`combat_and_abilities/`](combat_and_abilities/README.md) — Combat & Player Abilities
| File | What It Does | Devices Needed |
| --- | --- | --- |
| [`combat_and_abilities/double_life.verse`](combat_and_abilities/double_life.verse) | Per-player auto-revive with configurable lives, delay, health & shield | Down But Not Out Device |
| [`combat_and_abilities/freeze_on_hit.verse`](combat_and_abilities/freeze_on_hit.verse) | Freezes damaged targets in stasis while attacker holds a key item (safe re-hit extension) | Conditional Button *(+ optional Class/Timer/HUD)* |
| [`combat_and_abilities/input_impulse_ability.verse`](combat_and_abilities/input_impulse_ability.verse) | Input Trigger-driven directional dash / air-boost with per-player cooldown, charge pool & ground/air reset | Input Trigger, Movement Modulator and/or Launch Trigger |
| [`combat_and_abilities/item_invisibility.verse`](combat_and_abilities/item_invisibility.verse) | Turns players invisible while holding a key item (state-diffed, no tick spam) | Conditional Button |
| [`combat_and_abilities/life_steal.verse`](combat_and_abilities/life_steal.verse) | Class-scoped lifesteal healing a configurable fraction of damage dealt | Class & Team Selector |
| [`combat_and_abilities/remote_explosive.verse`](combat_and_abilities/remote_explosive.verse) | Detonates and resets an Explosive Device in front of the player with cooldown & busy lock | Signal Remote Manager, Explosive Device |
| [`combat_and_abilities/spawn_immunity.verse`](combat_and_abilities/spawn_immunity.verse) | Configurable post-spawn invulnerability window that cancels early on damage dealt or fire input | None *(+ optional Spawners, Input Trigger, VFX, HUD, Audio)* |
| [`combat_and_abilities/timed_buff.verse`](combat_and_abilities/timed_buff.verse) | Timed class swap and/or Damage Amplifier Powerup with automatic revert | Conditional Button(s), Timer Device |
| [`combat_and_abilities/underground_teleport.verse`](combat_and_abilities/underground_teleport.verse) | Per-player vertical phase teleport underground with auto-return or manual toggle | Signal Remote Manager |

### [`economy_and_progression/`](economy_and_progression/README.md) — Economy, Persistence & Progression
| File | What It Does | Devices Needed |
| --- | --- | --- |
| [`economy_and_progression/afk_income_zone.verse`](economy_and_progression/afk_income_zone.verse) | Passive interval income while standing in a zone (exploit-proof enter/exit guard) | Mutator Zone *(+ optional Item Granter)* |
| [`economy_and_progression/area_unlock_gate.verse`](economy_and_progression/area_unlock_gate.verse) | Persistent per-player pay-to-unlock Barrier gates (never double-charges unlocked players) | Barrier, Button, hidden Conditional Button |
| [`economy_and_progression/daily_challenges.verse`](economy_and_progression/daily_challenges.verse) | Persistent UTC daily quests with cumulative (`"total"`) & high-score (`"best"`) goals | None *(+ optional test Buttons)* |
| [`economy_and_progression/daily_gift.verse`](economy_and_progression/daily_gift.verse) | Persistent UTC daily login streak NPC with scaling rewards | Character Device *(+ optional Item Granter)* |
| [`economy_and_progression/economy_math.verse`](economy_and_progression/economy_math.verse) | Pure math library: exponential upgrade curves, bulk costs, diminishing payouts, UTC rollovers | None |
| [`economy_and_progression/one_time_code_redeemer.verse`](economy_and_progression/one_time_code_redeemer.verse) | Persistent per-player claimed-ID validator (`TryRedeem(Player, CodeId)`) with duplicate rejection & optional button/reward wiring | None *(+ optional Buttons, Item Granters, Triggers)* |
| [`economy_and_progression/persistence/`](economy_and_progression/persistence/README.md) | Modular 3-file Verse Persistence starter (`Money`, `XP`, `Eliminations` + Increment/Decrement/Set) | None *(+ optional demo Buttons)* |

### [`game_flow_and_rounds/`](game_flow_and_rounds/README.md) — Match Flow, Teams & Leaderboards
| File | What It Does | Devices Needed |
| --- | --- | --- |
| [`game_flow_and_rounds/countdown_clock.verse`](game_flow_and_rounds/countdown_clock.verse) | Drift-free countdown clock (`Start`/`Pause`/`Resume`/`Reset`/`Cancel`), `MM:SS` formatter, threshold callbacks & `CompletedEvent` | None *(+ optional Triggers)* |
| [`game_flow_and_rounds/leaderboard_sorter.verse`](game_flow_and_rounds/leaderboard_sorter.verse) | Deterministic top-N sorter for `[player]int` & `[player]float` with competition ranks (`1, 1, 3`), tie-breaking & Billboard updates | None *(+ optional Billboard Devices)* |
| [`game_flow_and_rounds/match_state_machine.verse`](game_flow_and_rounds/match_state_machine.verse) | 4-phase round loop (`WaitingForPlayers -> Warmup -> Playing -> PostRound`) with `EndRoundEarly()` hook | None *(+ optional Teleporters)* |
| [`game_flow_and_rounds/random_event_runner.verse`](game_flow_and_rounds/random_event_runner.verse) | Array-driven random Cinematic Sequence & Timer runner with anti-repeat | Conditional Button, Cinematic Sequences |
| [`game_flow_and_rounds/streak_tracker.verse`](game_flow_and_rounds/streak_tracker.verse) | Per-player streak/combo counter with optional auto-decay, milestone Triggers & elim/leave reset | None *(+ optional Triggers)* |
| [`game_flow_and_rounds/team_balancer.verse`](game_flow_and_rounds/team_balancer.verse) | Keeps N teams balanced across initial spawn, join-in-progress & disconnects with optional auto-rebalance and shuffle | Class & Team Selectors (2+) *(+ optional Triggers)* |

### [`players_and_lifecycle/`](players_and_lifecycle/README.md) — Player Lifecycle, Spawning & Stats
| File | What It Does | Devices Needed |
| --- | --- | --- |
| [`players_and_lifecycle/inactivity_monitor.verse`](players_and_lifecycle/inactivity_monitor.verse) | Idle/AFK detector tracking position & view rotation delta with `OnBecameIdle`/`OnResumedActive` and Trigger/Teleporter hooks | None *(+ optional Triggers, Teleporters)* |
| [`players_and_lifecycle/instant_respawn.verse`](players_and_lifecycle/instant_respawn.verse) | Instant respawn on elimination at an editable prop marker or world coordinates | Elimination Manager *(+ optional Prop marker)* |
| [`players_and_lifecycle/player_lifecycle.verse`](players_and_lifecycle/player_lifecycle.verse) | Session & player lifecycle hub (join-in-progress, elimination, respawn, leave cleanup & auto-cancelable loops) | None *(+ optional Player Spawners)* |
| [`players_and_lifecycle/player_targeting.verse`](players_and_lifecycle/player_targeting.verse) | Reusable `FindClosestCharacter[]` spatial helper with self-exclusion & range cap | None |
| [`players_and_lifecycle/stat_modifier_stack.verse`](players_and_lifecycle/stat_modifier_stack.verse) | Per-player source-keyed buff/multiplier stack (`AddModifier`/`RemoveModifier`/`GetTotalMultiplier`) with race-safe timed expiry | None *(+ optional test Buttons)* |

### [`props_and_companions/`](props_and_companions/README.md) — Props, Hauling, Pets & Animators
| File | What It Does | Devices Needed |
| --- | --- | --- |
| [`props_and_companions/hauling_controller.verse`](props_and_companions/hauling_controller.verse) | Pick up, carry (horizon-locked), and deliver Creative Props with a delivery reward hook | Creative Props, Buttons, Mutator Zone |
| [`props_and_companions/hauling_controller_scene_graph.verse`](props_and_companions/hauling_controller_scene_graph.verse) | Scene Graph entity version of the hauling controller | Buttons, Mutator Zone *(Scene Graph)* |
| [`props_and_companions/pet_follow_prop.verse`](props_and_companions/pet_follow_prop.verse) | Smooth hovering Creative Prop pet follower with bobbing & leave cleanup | Creative Prop, Button |
| [`props_and_companions/pet_follow_scene_graph.verse`](props_and_companions/pet_follow_scene_graph.verse) | Per-player multiplayer Scene Graph pet entity spawner & follower | Button *(Scene Graph)* |
| [`props_and_companions/prop_follow_player.verse`](props_and_companions/prop_follow_player.verse) | Smoothly moves any Creative Prop toward a spawned player with XYZ offset | Creative Prop, Player Spawner |
| [`props_and_companions/prop_pose_animator.verse`](props_and_companions/prop_pose_animator.verse) | Multi-pose Creative Prop transform animator (`Toggle`, `StepForward`, `OneShot`, `Loop`, `PingPong`, pause & auto-return) | Creative Prop *(+ optional Button/Trigger)* |

### [`world_and_interactions/`](world_and_interactions/README.md) — Pickups, Proximity, Teleporters & FX
| File | What It Does | Devices Needed |
| --- | --- | --- |
| [`world_and_interactions/crate_pickup_system.verse`](world_and_interactions/crate_pickup_system.verse) | Multi-crate loot pickups with auto-snapped Beacon waypoints & optional respawn timer | Button, Item Granter *(+ optional Beacon, Prop)* |
| [`world_and_interactions/fx_cue_bundle.verse`](world_and_interactions/fx_cue_bundle.verse) | Reusable audiovisual cue bundle (VFX, Audio, Cinematic, HUD) with `Play(Agent)`/`PlayForAll()` & Remote/Trigger wiring | Optional VFX, Audio, Cinematic, HUD, Signal Remote, Trigger |
| [`world_and_interactions/proximity_detector.verse`](world_and_interactions/proximity_detector.verse) | Lightweight distance-based enter/exit detector around any Creative Prop or Device with hysteresis, 2D/3D mode & elim/leave cleanup | None *(+ optional Prop/Device & Triggers)* |
| [`world_and_interactions/random_teleporter.verse`](world_and_interactions/random_teleporter.verse) | Teleports entering players to a random destination with per-player avoid-repeat | Mutator Zone, Teleporters (2+) |

### [`ui_hud/`](ui_hud/README.md) — Pure Verse HUD Widgets (Zero UMG Assets)
| File | What It Does | Devices Needed |
| --- | --- | --- |
| [`ui_hud/floaters.verse`](ui_hud/floaters.verse) | Rising, fading floating combat/reward text (`ShowFloater(Player, "+50", NamedColors.Gold)`) | None |
| [`ui_hud/progress_bar_hud.verse`](ui_hud/progress_bar_hud.verse) | Smooth pure-Verse HUD progress bar for XP, stamina, boss HP, or capture meters with color thresholds & leave cleanup | None *(+ optional Demo Button)* |
| [`ui_hud/toasts.verse`](ui_hud/toasts.verse) | Queued top-center notification banners with fade & max-visible cap (`ShowToast(...)`) | None |

### [`core_utilities/`](core_utilities/README.md) — Reusable Building Blocks
| File | What It Does | Devices Needed |
| --- | --- | --- |
| [`core_utilities/cooldown_manager.verse`](core_utilities/cooldown_manager.verse) | Per-player ability cooldown class with `TryUse[Player]` & disconnect cleanup | None |
| [`core_utilities/number_formatter.verse`](core_utilities/number_formatter.verse) | Formats large numbers (`1.3K`, `4.5M`, `1.5Sp`, `4,500,000`) | None |
| [`core_utilities/weighted_rng.verse`](core_utilities/weighted_rng.verse) | Weighted drop tables with luck scaling and per-player pity guarantee | None |

### [`starters/`](starters/README.md) — Templates & Beginner References
| File | What It Does | Devices Needed |
| --- | --- | --- |
| [`starters/device_template.verse`](starters/device_template.verse) | Minimal, clean starter boilerplate for new UEFN Creative Devices | None |
| [`starters/maybe_agent_example.verse`](starters/maybe_agent_example.verse) | Beginner reference for safely unwrapping `?agent` device events | Elimination Manager, Item Granter |

---

## Design Standards
Scripts in this repository follow five core rules:
1. **Multiplayer-safe**: stateful devices track per-player state in `[player]T` maps, handle join-in-progress via `PlayerAddedEvent` or event-driven lazy initialization, and clean up per-player runtime maps on `PlayerRemovedEvent` where applicable.
2. **Plug-and-play**: device tunables are exposed via `@editable` with safe defaults (pure-Verse UI helpers expose top-of-file constants) and include a `UEFN Setup` checklist.
3. **Zero collisions**: safe to drop the entire repository into a single UEFN project at once (category submodules are exported via `module_exports.verse`).
4. **Minimal imports**: only the `using` modules each file actually needs.
5. **No log spam**: runtime debug prints are gated behind `@editable DebugLog : logic = false` (or `RunExampleOnStart`, except explicit example demo buttons).

---

## Community & Support
- **Discord:** [Join the Discord Server](https://discord.gg/kr7xzJjkQP)
- **Patreon:** [Support on Patreon](https://www.patreon.com/cw/GrinernCreates)
