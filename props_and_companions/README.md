# Props & Companions (`props_and_companions/`)

Horizon-locked prop hauling, floating pet followers (both Creative Prop and Scene Graph versions), smooth player-tracking props, and a multi-pose prop transform animator for doors, elevators, drawbridges, and moving platforms.

[← Back to Main Catalog](../README.md)

> **Scene Graph Note**: Scripts ending in `_scene_graph.verse` require **Experimental -> Scene Graph** enabled in your UEFN Project Settings.

---

## Systems in This Folder

| File | Device Class | Summary | Required Devices |
| --- | --- | --- | --- |
| [`hauling_controller.verse`](hauling_controller.verse) | `hauling_controller` | Pick up, carry (horizon-locked), and deliver Creative Props with a delivery reward hook | Creative Props, Buttons, Mutator Zone |
| [`hauling_controller_scene_graph.verse`](hauling_controller_scene_graph.verse) | `hauling_controller_scene_graph` | Scene Graph entity version of the hauling controller | Buttons, Mutator Zone *(Scene Graph)* |
| [`pet_follow_prop.verse`](pet_follow_prop.verse) | `pet_follow_prop` | Smooth hovering Creative Prop pet follower with bobbing & leave cleanup | Creative Prop, Button |
| [`pet_follow_scene_graph.verse`](pet_follow_scene_graph.verse) | `pet_follow_scene_graph` | Per-player multiplayer Scene Graph pet entity spawner & follower | Button *(Scene Graph)* |
| [`prop_follow_player.verse`](prop_follow_player.verse) | `prop_follow_player_device` | Smoothly moves any Creative Prop toward a spawned player with XYZ offset | Creative Prop, Player Spawner |
| [`prop_pose_animator.verse`](prop_pose_animator.verse) | `prop_pose_animator_device` | Multi-pose Creative Prop animator (`Toggle`, `StepForward`, `OneShot`, `Loop`, `PingPong`) | Creative Prop *(optional Button/Trigger)* |

---

## 1. Hauling Controller (`hauling_controller.verse`)

Players pick up Creative Props, carry them smoothly in front of themselves (horizon-locked so looking up/down never pulls the prop into the camera), and deliver them into a Delivery Zone (with a `RewardValue` hook ready for your own economy/item-granter call). Cleanly cancels carry movement on delivery, elimination, or disconnect.

### UEFN Devices
- **Required**: Per-item `creative_prop` + `button_device`, plus one `mutator_zone_device` (`DeliveryZone`)
- **Optional**: None

### Wiring Steps
1. For each haulable item, place a **Creative Prop** and a **Button Device** nearby.
2. Place a **Mutator Zone Device** as your drop-off area -> assign `DeliveryZone`.
3. Place `hauling_controller`, add each item to `HaulableItems`, and tune carry distance/height and respawn delay.

### `@editable` Options
**Device fields (`hauling_controller`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `HaulableItems` | `[]haulable_item` | `array{}` | List of props + pickup buttons |
| `DeliveryZone` | `mutator_zone_device` | `mutator_zone_device{}` | Drop-off zone that completes delivery |
| `CarryForwardDistance` | `float` | `150.0` | Distance held in front of the player (cm) |
| `CarryHeightOffset` | `float` | `40.0` | Height offset relative to player center (cm) |
| `RespawnDelaySeconds` | `float` | `5.0` | Delay before a delivered prop respawns at its start location |
| `DebugLog` | `logic` | `false` | Prints pickup/delivery logs when `true` |

**Per-item fields (`haulable_item`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `Prop` | `creative_prop` | `creative_prop{}` | Creative Prop that gets carried |
| `PickupButton` | `button_device` | `button_device{}` | Button pressed to pick up the prop |
| `ItemName` | `string` | `"Crate"` | Display name for logs |
| `RewardValue` | `int` | `50` | Reward value emitted via `OnItemDelivered` (for your economy/score script) |
| `OptionalRewardGranter` | `?item_granter_device` | `false` | Optional Item Granter triggered automatically on delivery |

---

## 2. Hauling Controller — Scene Graph (`hauling_controller_scene_graph.verse`)

Spawns Scene Graph entities at pickup stations, carries them smoothly in front of the player (horizon-locked unit forward vector), and respawns them after delivery into `DeliveryZone`.

### UEFN Devices
- **Required**: `button_device` per station, `mutator_zone_device` (`DeliveryZone`), **Scene Graph** enabled in Project Settings

### Wiring Steps
1. Enable **Experimental -> Scene Graph** in UEFN Project Settings.
2. Place `hauling_controller_scene_graph`, add entries to `PickupStations` (each with a Button + `SpawnLocation`), and assign `DeliveryZone`.

### `@editable` Options
**Device fields (`hauling_controller_scene_graph`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `PickupStations` | `[]sg_pickup_station` | `array{}` | List of Scene Graph pickup stations |
| `DeliveryZone` | `mutator_zone_device` | `mutator_zone_device{}` | Drop-off Mutator Zone |
| `CarryForwardDistance` | `float` | `140.0` | Distance held in front of the player (cm) |
| `CarryHeightOffset` | `float` | `35.0` | Height offset while carrying (cm) |
| `ItemScale` | `float` | `0.55` | Uniform scale applied to spawned Scene Graph item |
| `CarryEaseSpeed` | `float` | `0.35` | Position smoothing factor (clamped to `0.05..1.0`) |
| `RespawnDelaySeconds` | `float` | `5.0` | Respawn delay after delivery |
| `DebugLog` | `logic` | `false` | Prints pickup/delivery logs when `true` |

**Per-station fields (`sg_pickup_station`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `PickupButton` | `button_device` | `button_device{}` | Button to pick up the entity |
| `SpawnLocation` | `vector3` | `{Forward := 0.0, Left := 0.0, Up := 100.0}` | LUF world coordinates (`/Verse.org/SpatialMath`) where the entity spawns |
| `ItemName` | `string` | `"Crate"` | Friendly name |
| `RewardValue` | `int` | `50` | Reward value emitted via `OnItemDelivered` (for your economy/score script) |
| `OptionalRewardGranter` | `?item_granter_device` | `false` | Optional Item Granter triggered automatically on delivery |

---

## 3. Pet Follow Prop (`pet_follow_prop.verse`)

Single-owner Creative Prop follower: smoothly hovers one shared Creative Prop beside and behind its current owner with sine-wave bobbing (for independent per-player pets, use `pet_follow_scene_graph.verse` or place one prop + device per player slot). Uses a yaw-only unit basis so pitching the camera up/down never pulls the pet into the player, and cleanly releases ownership on disconnect.

### UEFN Devices
- **Required**: `creative_prop` (`PetProp`), `button_device` (`EquipButton`)

### Wiring Steps
1. Place your pet **Creative Prop** and a **Button Device** to equip/unequip it.
2. Place `pet_follow_prop`, assign `PetProp` and `EquipButton`, and set `AllowStealing` as desired.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `PetProp` | `creative_prop` | `creative_prop{}` | Creative Prop that follows the owner |
| `EquipButton` | `button_device` | `button_device{}` | Toggles equipping/unequipping the pet |
| `FollowDistanceBehind` | `float` | `110.0` | Distance behind the player (cm) |
| `FollowOffsetRight` | `float` | `85.0` | Offset to the player's right side (cm) |
| `FollowHeightOffset` | `float` | `40.0` | Height offset above player center (cm) |
| `BobHeight` | `float` | `10.0` | Sine-wave vertical bob amplitude (cm) |
| `BobSpeed` | `float` | `4.0` | Bobbing frequency |
| `MoveStepSeconds` | `float` | `0.08` | Update step duration for `MoveTo` |
| `PetYawOffsetDegrees` | `float` | `0.0` | Extra yaw rotation to align mesh forward axis |
| `AllowStealing` | `logic` | `false` | If `false`, another player cannot steal an equipped pet |
| `DebugLog` | `logic` | `false` | Prints equip/unequip logs when `true` |

---

## 4. Pet Follow — Scene Graph (`pet_follow_scene_graph.verse`)

Spawns an independent Scene Graph pet entity **per player** with smooth easing and bobbing, yaw-only camera basis, and automatic cleanup on player leave.

### UEFN Devices
- **Required**: `button_device` (`SpawnPetButton`), **Scene Graph** enabled in Project Settings

### Wiring Steps
1. Enable **Experimental -> Scene Graph** in UEFN Project Settings.
2. Place a **Button Device** and assign `SpawnPetButton` on `pet_follow_scene_graph`.
3. *(Optional)* Replace the default `sphere{Entity := PetEntity}` mesh component in code with your own custom mesh component.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `SpawnPetButton` | `button_device` | `button_device{}` | Toggles spawning/despawning each player's own pet |
| `OffsetForward` | `float` | `-90.0` | Forward/back offset in cm (negative = behind player) |
| `OffsetLeft` | `float` | `85.0` | Left/right offset in cm |
| `OffsetUp` | `float` | `20.0` | Vertical offset in cm |
| `PetScale` | `float` | `0.35` | Uniform scale of the pet entity |
| `EaseSpeed` | `float` | `0.25` | Position smoothing factor (clamped to `0.05..1.0`) |
| `PetYawOffsetDegrees` | `float` | `0.0` | Extra yaw rotation in degrees |
| `DebugLog` | `logic` | `false` | Prints spawn/despawn logs when `true` |

---

## 5. Prop Follow Player (`prop_follow_player.verse`)

Single-owner follower: smoothly moves a Creative Prop toward a spawned player's live world position with an editable XYZ offset and smoothing factor, preserving the prop's initial rotation. Cancels any previous follow loop cleanly when a new player spawns or disconnects.

### UEFN Devices
- **Required**: `creative_prop` (`PropToFollow`), `player_spawner_device` (`TargetSpawner`)

### Wiring Steps
1. Place any **Creative Prop** -> assign `PropToFollow`.
2. Place a **Player Spawner Device** -> assign `TargetSpawner`.
3. Tune `OffsetCm`, `SmoothFactor` (`0.1` = floaty, `1.0` = snappy), and `StepSeconds`.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `PropToFollow` | `creative_prop` | `creative_prop{}` | Creative Prop that tracks the player |
| `TargetSpawner` | `player_spawner_device` | `player_spawner_device{}` | Attaches the prop to whoever spawns here |
| `OffsetCm` | `vector3` | `(0.0, 0.0, 120.0)` | World XYZ offset from player position (cm) |
| `SmoothFactor` | `float` | `0.25` | Lerp smoothing factor per step |
| `StepSeconds` | `float` | `0.08` | Duration of each `MoveTo` step |
| `AllowReassign` | `logic` | `true` | If `false`, stays locked to the current owner until they leave |
| `DebugLog` | `logic` | `false` | Prints attach logs when `true` |

---

## 6. Prop Pose Animator (`prop_pose_animator.verse`)

Smoothly animates any Creative Prop across N `@editable` poses (position, rotation, and optional scale). Reusable primitive for doors, elevators, drawbridges, secret walls, chests, and moving platforms.

### Supported Modes (`prop_pose_mode`)
- `Toggle`: Switches between Pose 0 (start) and Pose 1 (open/end).
- `StepForward`: Advances to the next pose (`0 -> 1 -> ... -> N-1 -> 0`).
- `OneShot`: Plays through all poses once (`0 -> 1 -> ... -> N-1`).
- `Loop`: Continuously cycles `0 -> 1 -> ... -> N-1 -> 0`.
- `PingPong`: Continuously sweeps `0 -> 1 -> ... -> N-1 -> ... -> 0`.

### UEFN Devices
- **Required**: `creative_prop` (`TargetProp`)
- **Optional**: `OptionalButton` (`button_device`), `OptionalTrigger` (`trigger_device`), per-pose `OptionalMarkerProp` (`creative_prop`)

### Wiring Steps
1. Place a **Creative Prop** -> assign `TargetProp`.
2. Add 1+ entries to `Poses` (set `PositionOffsetCm` / `YawDegrees` / `PitchDegrees` / `RollDegrees`, **or** assign an `OptionalMarkerProp` to copy its exact transform). Pose 0 is automatically the prop's starting transform.
3. Assign `OptionalButton` or `OptionalTrigger` (or enable `StartOnBegin = true` for `Loop` / `PingPong` platforms).

### `@editable` Options
**Device fields (`prop_pose_animator_device`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `TargetProp` | `creative_prop` | `creative_prop{}` | Prop to animate |
| `Mode` | `prop_pose_mode` | `Toggle` | Playback mode (`Toggle`, `StepForward`, `OneShot`, `Loop`, `PingPong`) |
| `Poses` | `[]prop_pose` | `array{}` | Target poses (appended after Pose 0 if `IncludeStartPoseAsIndexZero` is `true`) |
| `IncludeStartPoseAsIndexZero` | `logic` | `true` | Automatically saves the prop's initial transform as Pose 0 |
| `UseLocalSpaceOffsets` | `logic` | `false` | Applies `PositionOffsetCm` in prop local space instead of world space |
| `DefaultMoveDurationSeconds` | `float` | `1.5` | Default transition duration when a pose leaves `MoveDurationSeconds < 0` |
| `DefaultPauseSeconds` | `float` | `0.5` | Default pause between poses in multi-pose modes |
| `AutoReturnDelaySeconds` | `float` | `0.0` | Auto-returns to Pose 0 after N seconds (`0.0` = disabled) |
| `RetriggerPolicy` | `prop_pose_retrigger_policy` | `IgnoreWhileMoving` | Behavior when activated mid-animation |
| `StartOnBegin` | `logic` | `false` | Starts playback automatically on game start |
| `OptionalButton` | `?button_device` | `false` | Button that calls `Activate()` |
| `OptionalTrigger` | `?trigger_device` | `false` | Trigger that calls `Activate()` |
| `DebugLog` | `logic` | `false` | Prints pose transitions when `true` |

**Per-pose fields (`prop_pose`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `PositionOffsetCm` | `vector3` | `(0.0, 0.0, 0.0)` | Offset from start position (ignored if `OptionalMarkerProp` is set) |
| `YawDegrees` / `PitchDegrees` / `RollDegrees` | `float` | `0.0` | Rotation offsets in degrees |
| `ScaleMultiplier` | `vector3` | `(1.0, 1.0, 1.0)` | Scale multiplier applied to the prop's starting scale |
| `OptionalMarkerProp` | `?creative_prop` | `false` | Copies this prop's exact transform as the pose target |
| `MoveDurationSeconds` | `float` | `-1.0` | Override transition time (`< 0` uses device default) |
| `PauseSeconds` | `float` | `-1.0` | Override pause time (`< 0` uses device default) |

### Copy-Paste Verse Usage
```verse
@editable
VaultDoor : prop_pose_animator_device = prop_pose_animator_device{}

OpenVault() : void =
    VaultDoor.GoToPose(1)

CloseVaultImmediately() : void =
    VaultDoor.SnapToPose(0)
```
