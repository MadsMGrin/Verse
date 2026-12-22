# Obby / Parkour & Speedrun System (`systems/obby_parkour/`)

Drop-in parkour / deathrun / speedrun controller with strict anti-skip checkpoint ordering, instant zero-screen fall-zone and elimination respawn, persistent Personal Best (PB) times, live split banners, and a built-in zero-UMG HUD (`Stage 4/12 | 00:42.1 | PB 00:39.8`).

[← Back to Systems](../README.md) • [Main Catalog](../../README.md)

---

## 2-Minute UEFN Setup
1. Copy `systems/obby_parkour/` into your UEFN project's `Content/` folder and run **Verse -> Build Verse Code**.
2. Drag **`obby_parkour_system_device`** into your island and populate `Checkpoints` **in course order** (index `0` = Start / Spawn pad pre-assigned as Stage 1 on join & reset; index `1+` = checkpoints players reach; last index = Finish).
3. Per checkpoint, assign `OptionalZone` (Mutator Zone) and/or `OptionalTrigger`, plus an optional `OptionalRespawnMarker` prop.
4. *(Optional)* Add fall-death Mutator Zones below your course to `FallRespawnZones`, wire `OptionalResetRunButton` / `OptionalReturnToCheckpointButton`, and play!

> **Collision-Safe Warp**: `WarpToCurrentCheckpoint` offsets spawns by `RespawnZOffsetCm` (default `180.0` cm) and automatically retries `+100.0` cm higher if a tall marker prop blocks `TeleportTo`.

---

## `@editable` Options

### Device (`obby_parkour_system_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `Checkpoints` | `[]obby_checkpoint_entry` | `array{}` | Ordered checkpoints (index 0 = Start, last = Finish) |
| `FallRespawnZones` | `[]mutator_zone_device` | `array{}` | Entering any zone instantly warps the player back to their active checkpoint |
| `OptionalResetRunButton` | `?button_device` | `false` | Resets interacting player to Stage 1 with a fresh run timer |
| `OptionalReturnToCheckpointButton` | `?button_device` | `false` | Warps interacting player back to their active checkpoint |
| `OptionalFinishGranter` | `?item_granter_device` | `false` | Item Granter awarded on course completion |
| `OptionalFinishTrigger` | `?trigger_device` | `false` | Trigger fired with the finishing player |
| `OptionalFinishAudio` | `?audio_player_device` | `false` | Audio played to the finishing player |
| `StrictSequentialOrder` | `logic` | `true` | Anti-skip: only accepts `CurrentStage + 1` when `true` |
| `AutoRespawnOnElimination` | `logic` | `true` | Instantly respawns eliminated players at their current checkpoint |
| `RespawnZOffsetCm` | `float` | `180.0` | Height offset above checkpoint marker/zone (`0.0` = exact pivot Z) |
| `ShowHud` | `logic` | `true` | Renders built-in zero-UMG Stage / Timer / PB HUD & split banners |
| `DebugLog` | `logic` | `false` | Prints stage/skip/finish logs when `true` |

### Per-Checkpoint (`obby_checkpoint_entry`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `StageName` | `string` | `""` | Custom label (defaults to `"Stage N"` if empty) |
| `OptionalZone` | `?mutator_zone_device` | `false` | Walk-in Mutator Zone that claims this checkpoint |
| `OptionalTrigger` | `?trigger_device` | `false` | Step-on Trigger Device that claims this checkpoint |
| `OptionalRespawnMarker` | `?creative_prop` | `false` | Exact respawn reference prop (falls back to Zone/Trigger) |
| `OptionalReachAudio` | `?audio_player_device` | `false` | Audio cue when player claims this checkpoint |
| `OptionalReachVfx` | `?vfx_spawner_device` | `false` | World VFX burst when claimed |
| `OptionalStageRewardGranter` | `?item_granter_device` | `false` | Optional per-stage reward item |

---

## Copy-Paste Verse Usage (with `leaderboard_sorter`)
> Requires copying `game_flow_and_rounds/leaderboard_sorter.verse` into your project alongside `obby_parkour/`.

```verse
# If you copied only `obby_parkour/` into Content/, use `using { obby_parkour }`.
# If you copied the full `systems/` folder (or whole repo), use `using { systems.obby_parkour }`.
using { game_flow_and_rounds }
using { obby_parkour }

@editable
Obby : obby_parkour_system_device = obby_parkour_system_device{}

@editable
FastestTimesBoard : leaderboard_sorter_device = leaderboard_sorter_device{}

OnBegin<override>()<suspends> : void =
    Obby.OnCourseCompleted.Subscribe(HandleFinished)

HandleFinished(Info : obby_finish_info) : void =
    # Set FastestTimesBoard SortDirection = Ascending for lowest-time-first!
    FastestTimesBoard.SortAndDisplayFloat(Obby.GetAllPersonalBests())
```
