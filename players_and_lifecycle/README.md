# Players & Lifecycle (`players_and_lifecycle/`)

Session lifecycle orchestration, instant respawn, AFK/idle detection, spatial player targeting, and source-keyed stat/buff multiplier stacking.

[← Back to Main Catalog](../README.md)

---

## Systems in This Folder

| File | Device / Class | Summary | Required Devices |
| --- | --- | --- | --- |
| [`inactivity_monitor.verse`](inactivity_monitor.verse) | `inactivity_monitor_device` | Tracks position & view rotation delta to detect idle/AFK players with Trigger/Teleporter hooks | None *(optional Triggers, Teleporters)* |
| [`instant_respawn.verse`](instant_respawn.verse) | `instant_respawn_device` | Instant respawn on elimination at an editable prop marker or world coordinates | Elimination Manager *(optional Prop marker)* |
| [`player_lifecycle.verse`](player_lifecycle.verse) | `player_lifecycle_device` | Session & player lifecycle hub (join-in-progress, elimination, respawn, leave cleanup & auto-cancelable loops) | None *(optional Player Spawners)* |
| [`player_targeting.verse`](player_targeting.verse) | `FindClosestCharacter[]` + example device | Reusable `<decides>` spatial helper to find the nearest active player with exclusion & range cap | None |
| [`stat_modifier_stack.verse`](stat_modifier_stack.verse) | `stat_modifier_stack` + example device | Per-player source-keyed buff/multiplier stack with race-safe timed expiry & change events | None *(optional test Buttons)* |

---

## 1. Inactivity Monitor (`inactivity_monitor.verse`)

Tracks each player's world position and view rotation delta against an anchored baseline over `IdleTimeoutSeconds`. Fires `OnBecameIdle(Player)` once when a player goes AFK and `OnResumedActive(Player)` once when they move, look around, or are marked active via `MarkPlayerActive`. Automatically re-anchors after AFK teleportation so teleporting an idle player never causes a false resume.

### UEFN Devices
- **Required**: None
- **Optional**: `OptionalOnBecameIdleTrigger`, `OptionalOnResumedActiveTrigger` (`trigger_device`), `OptionalIdleTeleporter`, `OptionalResumeTeleporter` (`teleporter_device`)

### Wiring Steps
1. Place `inactivity_monitor_device` in your island.
2. Tune `IdleTimeoutSeconds`, `PositionThresholdCm`, and `ViewRotationThresholdDegrees`.
3. *(Optional)* Wire `OptionalIdleTeleporter` (e.g., an AFK lounge) and `OptionalResumeTeleporter` (arena return pad), and/or Trigger Devices for HUD/audio feedback.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `IdleTimeoutSeconds` | `float` | `60.0` | Seconds of no movement/look before firing `OnBecameIdle` |
| `PollIntervalSeconds` | `float` | `0.5` | Interval between movement/rotation checks |
| `PositionThresholdCm` | `float` | `15.0` | Movement distance (cm) required to count as active |
| `ViewRotationThresholdDegrees` | `float` | `3.0` | Camera rotation (degrees) required to count as active |
| `EnabledAtStart` | `logic` | `true` | Starts monitoring automatically on `OnBegin()` |
| `PauseIdleTimerWhileEliminated` | `logic` | `true` | Pauses idle accumulation while a player is eliminated |
| `OptionalOnBecameIdleTrigger` | `?trigger_device` | `false` | Trigger fired with the player when they become idle |
| `OptionalOnResumedActiveTrigger` | `?trigger_device` | `false` | Trigger fired with the player when they resume activity |
| `OptionalIdleTeleporter` | `?teleporter_device` | `false` | Teleports the player here when they become idle |
| `OptionalResumeTeleporter` | `?teleporter_device` | `false` | Teleports the player here when they become active again |
| `DebugLog` | `logic` | `false` | Prints idle/resume transitions when `true` |

### Copy-Paste Verse Usage
```verse
@editable
InactivityMonitor : inactivity_monitor_device = inactivity_monitor_device{}

OnBegin<override>()<suspends> : void =
    InactivityMonitor.OnBecameIdle.Subscribe(HandleIdle)
    InactivityMonitor.OnResumedActive.Subscribe(HandleActive)

HandleIdle(Player : player) : void =
    Print("Player went AFK!")

HandleActive(Player : player) : void =
    Print("Player is back!")
```

---

## 2. Instant Respawn (`instant_respawn.verse`)

Immediately respawns eliminated players at an editable coordinate or at the transform of an optional reference prop/marker — skipping the standard respawn screen delay.

### UEFN Devices
- **Required**: `elimination_manager_device` (`ElimManager`)
- **Optional**: `creative_prop` (`OptionalRespawnMarker`)

### Wiring Steps
1. Place an **Elimination Manager Device** and assign `ElimManager`.
2. Either place any Creative Prop where you want players to respawn and assign `OptionalRespawnMarker`, **or** set `RespawnPosition` and `RespawnYawDegrees`.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `ElimManager` | `elimination_manager_device` | `elimination_manager_device{}` | Listens for player eliminations |
| `OptionalRespawnMarker` | `?creative_prop` | `false` | If set, respawns players at this prop's exact location & rotation |
| `RespawnPosition` | `vector3` | `(0.0, 0.0, 200.0)` | Fallback world position if no marker prop is assigned |
| `RespawnYawDegrees` | `float` | `0.0` | Fallback facing yaw in degrees |
| `RespawnDelaySeconds` | `float` | `0.1` | Brief delay before calling `Respawn()` |
| `DebugLog` | `logic` | `false` | Prints respawn logs when `true` |

---

## 3. Player Lifecycle Hub (`player_lifecycle.verse`)

Centralized session & player lifecycle hub tracking active players, join-in-progress (`PlayerAddedEvent`), eliminations, respawns (via optional Player Spawners or automatic character-state detection), and clean leave cleanup (`PlayerRemovedEvent`). Prevents downstream scripts from leaking per-player maps, subscriptions, or async loops.

### UEFN Devices
- **Required**: None
- **Optional**: `PlayerSpawners` (`[]player_spawner_device`) for instant spawn/respawn detection

### Wiring Steps
1. Place `player_lifecycle_device` in your island.
2. *(Optional)* Add your Player Spawners to `PlayerSpawners` (if left empty, respawns are detected automatically via character state).
3. Reference `Lifecycle : player_lifecycle_device` in any other device via `@editable`.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `PlayerSpawners` | `[]player_spawner_device` | `array{}` | Optional spawners for immediate spawn/respawn detection |
| `RespawnPollIntervalSeconds` | `float` | `0.2` | Polling interval for join/respawn character-state detection (also runs as a fallback alongside `PlayerSpawners`) |
| `DebugLog` | `logic` | `false` | Prints join/elim/respawn/leave events when `true` |

### Copy-Paste Verse Usage
```verse
@editable
Lifecycle : player_lifecycle_device = player_lifecycle_device{}

OnBegin<override>()<suspends> : void =
    # Replays already-connected players AND handles join-in-progress:
    Lifecycle.SubscribePlayerJoined(OnPlayerJoined, ?ReplayExisting := true)
    Lifecycle.PlayerEliminatedEvent.Subscribe(OnPlayerEliminated)
    Lifecycle.PlayerLeftEvent.Subscribe(OnPlayerLeft)

OnPlayerJoined(Player : player) : void =
    spawn{ RunPlayerLoop(Player) }

RunPlayerLoop(Player : player)<suspends> : void =
    # Automatically cancels when the player disconnects:
    race:
        Lifecycle.AwaitPlayerLeave(Player)
        loop:
            Sleep(1.0)
            # Per-player periodic work here
```

---

## 4. Player Targeting (`player_targeting.verse`)

Reusable `<decides>` spatial helper for finding the closest active `fort_character` to any world position, with optional self-exclusion and maximum range cap. Fails cleanly when no valid target exists instead of returning the caller.

### UEFN Devices
- **Required**: None
- **Optional**: `OptionalTestButton` (`button_device` on `player_targeting_example_device`)

### `@editable` Options (`player_targeting_example_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `OptionalTestButton` | `?button_device` | `false` | Optional test button that prints the nearest other player |

### Copy-Paste Verse Usage
```verse
FindNearestEnemy(Caster : fort_character)<decides><transacts> : fort_character =
    Origin := Caster.GetTransform().Translation
    FindClosestCharacter[GetPlayspace().GetPlayers(), Origin, ?Exclude := option{Caster}, ?MaxRangeCm := 2500.0]
```

---

## 5. Stat Modifier Stack (`stat_modifier_stack.verse`)

Per-player, source-keyed buff/multiplier stack that prevents overlapping boosts (speed, damage, VIP, limited-time events, potions) from clobbering each other when one refreshes or expires. Supports multiplicative (`1.5x * 2.0x = 3.0x`) or additive (`BaseMultiplier + (Value - 1.0)` per multiplier-form input, e.g. `1.5` + `2.0` -> `1.0 + 0.5 + 1.0 = 2.5x`) stacking, race-safe generation-token timed expiry, and `MultiplierChangedEvent`.

### UEFN Devices
- **Required**: None (pure Verse `stat_modifier_stack{}`)
- **Optional (demo device)**: `OptionalVipToggleButton`, `OptionalTimedBoostButton`, `OptionalEventBoostButton`

### `@editable` Options (`stat_modifier_example_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `OptionalVipToggleButton` | `?button_device` | `false` | Toggles a permanent `"vip"` modifier |
| `OptionalTimedBoostButton` | `?button_device` | `false` | Applies/refreshes a timed `"timed_boost"` modifier |
| `OptionalEventBoostButton` | `?button_device` | `false` | Applies a timed `"event_boost"` modifier |
| `VipMultiplier` | `float` | `1.5` | Multiplier value for VIP toggle |
| `TimedBoostMultiplier` | `float` | `2.0` | Multiplier value for timed boost |
| `TimedBoostDurationSeconds` | `float` | `5.0` | Duration of timed boost |
| `EventBoostMultiplier` | `float` | `1.25` | Multiplier value for event boost |
| `EventBoostDurationSeconds` | `float` | `10.0` | Duration of event boost |
| `DebugLog` | `logic` | `false` | Prints stack totals when `true` |

### Copy-Paste Verse Usage
```verse
DamageStack : stat_modifier_stack = stat_modifier_stack{
    BaseMultiplier := 1.0,
    StackMode := stat_modifier_mode.Multiplicative
}

ApplyBuffs(Player : player) : void =
    DamageStack.AddModifier(Player, "vip", 1.25)
    DamageStack.AddModifier(Player, "rage_potion", 1.5, ?Duration := option{10.0})
    TotalDamageMult := DamageStack.GetTotalMultiplier(Player) # 1.875

OnPlayerLeft(LeavingPlayer : player) : void =
    DamageStack.RemovePlayer(LeavingPlayer)
```
