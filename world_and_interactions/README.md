# World & Interactions (`world_and_interactions/`)

World-level interactive systems: loot crates with auto-snapped waypoints, lightweight prop/device proximity detectors, random teleporters, and reusable audiovisual FX cue bundles.

[← Back to Main Catalog](../README.md)

---

## Systems in This Folder

| File | Device Class | Summary | Required Devices |
| --- | --- | --- | --- |
| [`crate_pickup_system.verse`](crate_pickup_system.verse) | `crate_pickup_system_device` | Multi-crate loot pickups with auto-snapped Beacon waypoints & optional respawn timer | Button, Item Granter *(optional Beacon, Prop)* |
| [`fx_cue_bundle.verse`](fx_cue_bundle.verse) | `fx_cue_bundle_device` | Audiovisual cue bundle (VFX, Audio, Cinematic, HUD) with `Play(Agent)` / `PlayForAll()` & optional Remote/Trigger wiring | Optional VFX, Audio, Cinematic, HUD, Signal Remote, Trigger |
| [`proximity_detector.verse`](proximity_detector.verse) | `proximity_detector_device` | Lightweight distance-based enter/exit detector around any Prop or Device with hysteresis, 2D/3D mode & elim/leave cleanup | None *(optional Prop/Device & Triggers)* |
| [`random_teleporter.verse`](random_teleporter.verse) | `random_teleporter_device` | Teleports entering players to a random destination with per-player avoid-repeat | Mutator Zone, Teleporters (2+) |

---

## 1. Crate Pickup System (`crate_pickup_system.verse`)

Self-contained loot crate system that snaps each crate's optional Beacon waypoint to its interaction button, grants the configured Item Granter reward on pickup, hides the crate/waypoint, and optionally respawns it after `RespawnDelaySeconds`.

### UEFN Devices
- **Required (per crate in `Crates`)**: `button_device`, `item_granter_device`
- **Optional (per crate)**: `beacon_device` (`OptionalWaypoint`), `creative_prop` (`OptionalVisualProp`)

### Wiring Steps
1. Place `crate_pickup_system_device` in your island.
2. Add entries to `Crates`, assigning `InteractButton`, `RewardGranter`, and optional `OptionalWaypoint` / `OptionalVisualProp`.
3. Set `RespawnDelaySeconds > 0.0` for respawning crates (`0.0` = one-time pickup).

### `@editable` Options
**Device fields (`crate_pickup_system_device`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `Crates` | `[]crate_entry` | `array{}` | Configured loot crates |
| `DebugLog` | `logic` | `false` | Prints pickup/respawn logs when `true` |

**Per-crate fields (`crate_entry`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `InteractButton` | `button_device` | `button_device{}` | Button players interact with to loot the crate |
| `RewardGranter` | `item_granter_device` | `item_granter_device{}` | Item Granter triggered on pickup |
| `OptionalWaypoint` | `?beacon_device` | `false` | Beacon auto-snapped to the button and hidden while looted |
| `OptionalVisualProp` | `?creative_prop` | `false` | Visual crate prop hidden while looted |
| `RespawnDelaySeconds` | `float` | `0.0` | Seconds until crate respawns (`0.0` = stays looted) |

---

## 2. FX Cue Bundle (`fx_cue_bundle.verse`)

Combines any subset of optional feedback devices (VFX Spawner, Audio Player, Cinematic Sequence, HUD Message) into one reusable audiovisual cue with `Play(Agent)`, `PlayForAll()`, `Stop(Agent)`, and `StopForAll()`. Supports optional zero-code Signal Remote or Trigger Device wiring with per-player anti-spam cooldown.

> **UEFN Caveat**: `vfx_spawner_device` is world-global (not per-agent), so `Play(Agent)` / `Stop(Agent)` restarts or disables `VfxDevice` for all players while Audio, Sequence, and HUD Message stay scoped to `Agent`.

### UEFN Devices
- **Required**: None (assign any combination of feedback devices you need)
- **Optional**: `vfx_spawner_device`, `audio_player_device`, `cinematic_sequence_device`, `hud_message_device`, `signal_remote_manager_device`, `trigger_device`

### Wiring Steps
1. Place `fx_cue_bundle_device` and assign any subset of `VfxDevice`, `AudioDevice`, `SequenceDevice`, and `HudMessageDevice`.
2. *(Optional zero-code)* Assign `RemoteManager` and/or `TriggerDevice` and tune `CooldownSeconds` and `BroadcastToAll`.
3. Or call `CueBundle.Play(Agent)` / `CueBundle.PlayForAll()` directly from Verse.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `VfxDevice` | `?vfx_spawner_device` | `false` | Optional VFX Spawner enabled on play |
| `AudioDevice` | `?audio_player_device` | `false` | Optional Audio Player played on play |
| `SequenceDevice` | `?cinematic_sequence_device` | `false` | Optional Cinematic Sequence played on play |
| `HudMessageDevice` | `?hud_message_device` | `false` | Optional HUD Message shown on play |
| `RemoteManager` | `?signal_remote_manager_device` | `false` | Optional Signal Remote trigger |
| `ListenSecondarySignal` | `logic` | `false` | Also listens to Secondary Signal (in addition to Primary) when `true` |
| `TriggerDevice` | `?trigger_device` | `false` | Optional Trigger Device that fires the cue |
| `CooldownSeconds` | `float` | `0.0` | Per-player anti-spam cooldown for Remote/Trigger activation |
| `BroadcastToAll` | `logic` | `false` | Calls `PlayForAll()` instead of `Play(Agent)` when triggered |
| `DebugLog` | `logic` | `false` | Prints play calls when `true` |

### Copy-Paste Verse Usage
```verse
@editable
LevelUpFx : fx_cue_bundle_device = fx_cue_bundle_device{}

OnPlayerLeveledUp(Agent : agent) : void =
    LevelUpFx.Play(Agent)

OnBossDefeated() : void =
    LevelUpFx.PlayForAll()
```

---

## 3. Proximity Detector (`proximity_detector.verse`)

Lightweight distance-based enter/exit detector around any Creative Prop (including moving props), Creative Device, or the detector device itself — without needing oversized Mutator Zones. Fires `OnEnteredEvent` once when a live player enters `RadiusCm` and `OnExitedEvent` / `OnExitedDetailEvent` once when they leave, are eliminated, or disconnect.

### UEFN Devices
- **Required**: None (centers on itself if no target prop/device is assigned)
- **Optional**: `OptionalTargetProp`, `OptionalTargetDevice`, `OptionalOnEnteredTrigger`, `OptionalOnExitedTrigger`

### Wiring Steps
1. Place `proximity_detector_device` in your island.
2. *(Optional)* Assign `OptionalTargetProp` (supports moving props) or `OptionalTargetDevice`. Leave both empty to center on the detector's own location.
3. Set `RadiusCm` (e.g., `300.0` = 3 meters) and optional `ExitHysteresisCm` to prevent rapid edge-flickering.
4. Wire `OptionalOnEnteredTrigger` / `OptionalOnExitedTrigger` or subscribe from Verse.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `OptionalTargetProp` | `?creative_prop` | `false` | Anchor prop (tracked live if moving) |
| `OptionalTargetDevice` | `?creative_device_base` | `false` | Anchor device (used if `OptionalTargetProp` is not set) |
| `CenterOffsetCm` | `vector3` | `(0.0, 0.0, 0.0)` | Offset from anchor position (cm) |
| `RadiusCm` | `float` | `300.0` | Enter radius in centimeters |
| `ExitHysteresisCm` | `float` | `0.0` | Extra buffer distance added to exit radius (`RadiusCm + ExitHysteresisCm`) |
| `Use2DDistance` | `logic` | `false` | Ignores Z height (cylinder check) when `true` |
| `PollIntervalSeconds` | `float` | `0.1` | Polling interval in seconds |
| `EnabledAtStart` | `logic` | `true` | Starts detecting automatically on `OnBegin()` |
| `OptionalOnEnteredTrigger` | `?trigger_device` | `false` | Trigger fired with the entering player |
| `OptionalOnExitedTrigger` | `?trigger_device` | `false` | Trigger fired with the exiting player |
| `DebugLog` | `logic` | `false` | Prints enter/exit logs when `true` |

### Copy-Paste Verse Usage
```verse
@editable
ShopProximity : proximity_detector_device = proximity_detector_device{}

OnBegin<override>()<suspends> : void =
    ShopProximity.OnEnteredEvent.Subscribe(OnNearShop)
    ShopProximity.OnExitedDetailEvent.Subscribe(OnLeftShop)

OnNearShop(Player : player) : void =
    Print("Player entered shop radius!")

OnLeftShop(Info : proximity_exit_info) : void =
    # Info also exposes Info.Player and Info.Reason (LeftRadius / Eliminated / PlayerLeft / Disabled)
    Print("Player left shop radius at {Info.DistanceCm} cm")
```

---

## 4. Random Teleporter (`random_teleporter.verse`)

Teleports any player entering `EntryZone` to a randomly chosen Teleporter Device from `Destinations`, with optional per-player avoid-repeat memory.

### UEFN Devices
- **Required**: `mutator_zone_device` (`EntryZone`), 2+ `teleporter_device` entries in `Destinations`

### Wiring Steps
1. Place a **Mutator Zone Device** at your portal entrance -> assign `EntryZone`.
2. Place 2 or more **Teleporter Devices** -> add them to `Destinations` on `random_teleporter_device`.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `EntryZone` | `mutator_zone_device` | `mutator_zone_device{}` | Zone that triggers teleportation on enter |
| `Destinations` | `[]teleporter_device` | `array{}` | Pool of destination Teleporter Devices |
| `AvoidImmediateRepeat` | `logic` | `true` | Uniformly avoids sending the same player to the same destination twice in a row |
| `DebugLog` | `logic` | `false` | Prints teleport destination logs when `true` |
