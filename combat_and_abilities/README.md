# Combat & Abilities (`combat_and_abilities/`)

Multiplayer-safe player abilities, combat perks, invulnerability windows, and active powerups. Stateful scripts track state per `player` and clean up automatically on disconnect.

[← Back to Main Catalog](../README.md)

---

## Systems in This Folder

| File | Device Class | Summary | Required Devices |
| --- | --- | --- | --- |
| [`double_life.verse`](double_life.verse) | `double_life_device` | Per-player auto-revive with configurable lives, delay, health & shield | Down But Not Out Device |
| [`freeze_on_hit.verse`](freeze_on_hit.verse) | `freeze_on_hit_device` | Freezes damaged targets in stasis while attacker holds a key item | Conditional Button |
| [`input_impulse_ability.verse`](input_impulse_ability.verse) | `input_impulse_ability_device` | Directional dash / mid-air boost with cooldowns, charge pools & ground reset | Input Trigger, Movement Modulator and/or Trigger |
| [`item_invisibility.verse`](item_invisibility.verse) | `item_invisibility_device` | Turns players invisible while holding a key item (state-diffed) | Conditional Button |
| [`life_steal.verse`](life_steal.verse) | `life_steal_device` | Class-scoped lifesteal healing a fraction of damage dealt | Class & Team Selector |
| [`remote_explosive.verse`](remote_explosive.verse) | `remote_explosive_device` | Detonates and resets an Explosive Device in front of the player | Signal Remote Manager, Explosive Device |
| [`spawn_immunity.verse`](spawn_immunity.verse) | `spawn_immunity_device` | Post-spawn invulnerability that cancels early on offense | None *(optional Spawners, Input Trigger, VFX, HUD, Audio)* |
| [`timed_buff.verse`](timed_buff.verse) | `timed_buff_device` | Timed class swap and/or Damage Amplifier Powerup with auto-revert | Conditional Button(s), Timer Device |
| [`underground_teleport.verse`](underground_teleport.verse) | `underground_teleport_device` | Vertical phase teleport underground with auto-return or manual toggle | Signal Remote Manager |

---

## 1. Double Life (`double_life.verse`)

Automatically revives downed players up to `ExtraLivesPerPlayer` times, restoring configurable Health and Shield. Each player tracks their own remaining lives independently.

### UEFN Devices
- **Required**: `down_but_not_out_device` (enable **DBNO** in Island Settings)
- **Optional**: None

### Wiring Steps
1. Enable **Down But Not Out (DBNO)** in your Island Settings.
2. Place a **Down But Not Out Device** in your island.
3. Place `double_life_device` and assign `DbnoDevice`.
4. Tune `ExtraLivesPerPlayer`, `ReviveDelaySeconds`, `ReviveHealth`, and `ReviveShield`.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `DbnoDevice` | `down_but_not_out_device` | `down_but_not_out_device{}` | DBNO device used to detect downs and trigger revives |
| `ExtraLivesPerPlayer` | `int` | `1` | Number of automatic revives granted per player |
| `ReviveDelaySeconds` | `float` | `1.0` | Delay before auto-revive fires after being downed |
| `ReviveHealth` | `float` | `100.0` | Health restored on revive |
| `ReviveShield` | `float` | `100.0` | Shield restored on revive |
| `DebugLog` | `logic` | `false` | Prints debug events when `true` |

### Copy-Paste Verse Usage
```verse
# Reset a player's extra lives at the start of a new round:
@editable
DoubleLife : double_life_device = double_life_device{}

OnRoundStarted(Players : []player) : void =
    for (Player : Players):
        DoubleLife.ResetLives(Player)
```

---

## 2. Freeze On Hit (`freeze_on_hit.verse`)

When a player holding the key item configured on `FreezeItemDetector` damages another player, the victim is placed into stasis for `FreezeDurationSeconds`. Re-hitting an already-frozen target extends their freeze cleanly instead of releasing them early.

### UEFN Devices
- **Required**: `conditional_button_device` (configured with the freeze weapon/item as Key Item)
- **Optional**: `ActivationButtons` (`[]conditional_button_device`), `FreezeClass` / `DefaultClass` (`class_and_team_selector_device`), `FreezeTimer` (`timer_device`), `FreezeHud` (`hud_message_device`)

### Wiring Steps
1. Place a **Conditional Button Device**, set its **Key Item** to your freeze weapon/item, and hide it out of reach.
2. Place `freeze_on_hit_device` and assign `FreezeItemDetector`.
3. *(Optional)* Wire `ActivationButtons`, `FreezeClass`, `DefaultClass`, `FreezeTimer`, and `FreezeHud` if players unlock the freeze perk temporarily.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `FreezeItemDetector` | `conditional_button_device` | `conditional_button_device{}` | Checks if the attacker is holding the freeze key item |
| `FreezeDurationSeconds` | `float` | `3.0` | Duration target stays in stasis per hit |
| `ActivationButtons` | `[]conditional_button_device` | `array{}` | Optional buttons that activate the temporary freeze class/timer |
| `FreezeClass` | `?class_and_team_selector_device` | `false` | Optional class applied on activation |
| `DefaultClass` | `?class_and_team_selector_device` | `false` | Optional class restored when `FreezeTimer` completes |
| `FreezeTimer` | `?timer_device` | `false` | Optional duration timer for the temporary perk |
| `FreezeHud` | `?hud_message_device` | `false` | Optional HUD banner shown on activation |
| `DebugLog` | `logic` | `false` | Prints freeze events when `true` |

---

## 3. Input Impulse Ability (`input_impulse_ability.verse`)

Input Trigger-driven directional dash and/or mid-air boost powered by a Movement Modulator Device and/or Launch Trigger, with independent per-player cooldowns, ground/air charge pools, automatic recharge, and landing resets.

### UEFN Devices
- **Required**: `input_trigger_device`, plus at least one of `movement_modulator_device` or `trigger_device`
- **Optional**: Separate air modulator/trigger, `OptionalGroundResetTrigger`, `OptionalCooldownRejectedTrigger`

### Wiring Steps
1. Place an **Input Trigger Device** and bind an action (e.g., Crouch, Sprint, or Fire).
2. Place a **Movement Modulator Device** configured with **Forward Impulse** (and/or a **Trigger Device** wired to VFX/Audio/Launch Pad).
3. Place `input_impulse_ability_device`, assign `InputTrigger`, and assign `OptionalMovementModulator` and/or `OptionalLaunchTrigger`.
4. *(Optional)* Assign `OptionalAirMovementModulator` / `OptionalAirLaunchTrigger` for a distinct mid-air dash feel.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `InputTrigger` | `input_trigger_device` | `input_trigger_device{}` | Input device that fires the dash |
| `AutoRegisterPlayers` | `logic` | `true` | Auto-registers joining & existing players with `InputTrigger` |
| `OptionalMovementModulator` | `?movement_modulator_device` | `false` | Primary dash Movement Modulator (also used in air if `OptionalAirMovementModulator` is unset) |
| `OptionalAirMovementModulator` | `?movement_modulator_device` | `false` | Optional Movement Modulator used while airborne |
| `OptionalLaunchTrigger` | `?trigger_device` | `false` | Optional Trigger fired on ground dash (and air dash if `OptionalAirLaunchTrigger` is unset) |
| `OptionalAirLaunchTrigger` | `?trigger_device` | `false` | Optional Trigger fired on air dash |
| `OptionalGroundResetTrigger` | `?trigger_device` | `false` | Optional Trigger fired when landing resets air charges or refills charges |
| `OptionalCooldownRejectedTrigger` | `?trigger_device` | `false` | Optional Trigger fired when dash is rejected (cooldown/no charges) |
| `MaxCharges` | `int` | `2` | Maximum total dash charges per player |
| `MaxAirCharges` | `int` | `1` | Maximum dashes allowed before touching ground again (`0` = unlimited up to `MaxCharges`) |
| `CooldownSeconds` | `float` | `0.75` | Minimum delay between consecutive dashes |
| `ChargeRechargeSeconds` | `float` | `3.0` | Time to regenerate 1 charge (`<= 0.0` disables timed regen) |
| `AllowOnGround` | `logic` | `true` | Allow activating while grounded |
| `AllowInAir` | `logic` | `true` | Allow activating while airborne |
| `AllowWhileDownButNotOut` | `logic` | `false` | Allow activating while DBNO |
| `ResetAirChargesOnGround` | `logic` | `true` | Reset air-use counter upon landing |
| `RefillAllChargesOnGround` | `logic` | `false` | Refill full charge pool upon landing |
| `ResetOnElimination` | `logic` | `true` | Reset charges & cooldown if eliminated while airborne (or during the landing-watch grace window) |
| `GroundCheckIntervalSeconds` | `float` | `0.1` | Polling interval for landing detection |
| `DebugLog` | `logic` | `false` | Prints dash debug logs when `true` |

### Copy-Paste Verse Usage
```verse
@editable
DashDevice : input_impulse_ability_device = input_impulse_ability_device{}

OnPickupDashOrb(Player : player) : void =
    DashDevice.GrantCharge(Player, 1)

OnNewRound(Player : player) : void =
    DashDevice.ResetPlayerCharges(Player)

WatchDashEvents()<suspends> : void =
    loop:
        Agent := DashDevice.ActivatedEvent.Await()
        # Trigger custom VFX, HUD, or score hooks for Agent
```

---

## 4. Item Invisibility (`item_invisibility.verse`)

Turns a player invisible while they actively hold the key item configured on `ItemDetector`, restoring visibility the moment they switch away. Uses state-diffing so `Hide()` / `Show()` is only called on transitions.

### UEFN Devices
- **Required**: `conditional_button_device`
- **Optional**: None

### Wiring Steps
1. Place a **Conditional Button Device**, set its **Key Item** to your invisibility item (e.g., Keycard), and hide it out of reach.
2. Place `item_invisibility_device` and assign `ItemDetector`.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `ItemDetector` | `conditional_button_device` | `conditional_button_device{}` | Detects whether each player is holding the key item |
| `CheckIntervalSeconds` | `float` | `0.25` | Polling interval in seconds |
| `DebugLog` | `logic` | `false` | Prints visibility transitions when `true` |

---

## 5. Life Steal (`life_steal.verse`)

Heals players with the Life Steal class for a configurable fraction of damage dealt to other players. Subscribes damage events once per player so heals never double-stack.

### UEFN Devices
- **Required**: `class_and_team_selector_device` (`LifeStealClass`)
- **Optional**: `class_and_team_selector_device` (`OptionalRevokeClass`)

### Wiring Steps
1. Place a **Class and Team Selector Device** for your Life Steal class.
2. *(Optional)* Place a default **Class and Team Selector Device** to revoke Life Steal when a player switches back.
3. Place `life_steal_device`, assign `LifeStealClass`, and tune `HealFraction` (`0.5` = 50% of damage dealt).

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `LifeStealClass` | `class_and_team_selector_device` | `class_and_team_selector_device{}` | Grants Life Steal when a player switches to this class |
| `OptionalRevokeClass` | `?class_and_team_selector_device` | `false` | Revokes Life Steal when a player switches to this class |
| `HealFraction` | `float` | `0.5` | Fraction of damage returned as health (`0.5` = 50%, `1.0` = 100%) |
| `IncludeShieldDamage` | `logic` | `true` | Also heals from shield damage dealt when `true` |
| `DebugLog` | `logic` | `false` | Prints heal calculations when `true` |

---

## 6. Remote Explosive (`remote_explosive.verse`)

Teleports an Explosive Device in front of the activating player, detonates it, resets it, and returns it to its original idle transform. Protected by an active busy lock and per-player cooldown so concurrent remote presses cannot break the reset cycle.

### UEFN Devices
- **Required**: `signal_remote_manager_device`, `explosive_device`
- **Optional**: None

### Wiring Steps
1. Place a **Signal Remote Manager Device** and grant its Signal Remote item to players.
2. Place an **Explosive Device** hidden underground when idle.
3. Place `remote_explosive_device` and assign `RemoteManager` and `ExplosiveDevice`.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `RemoteManager` | `signal_remote_manager_device` | `signal_remote_manager_device{}` | Listens for Primary and Secondary Signal Remote activation |
| `ExplosiveDevice` | `explosive_device` | `explosive_device{}` | Explosive moved in front of the player and detonated |
| `ForwardOffsetCm` | `float` | `120.0` | Distance in front of the player's view to spawn the blast (cm) |
| `ResetDelaySeconds` | `float` | `1.0` | Delay after detonation before resetting the Explosive Device |
| `CooldownSeconds` | `float` | `5.0` | Per-player cooldown in seconds |
| `DebugLog` | `logic` | `false` | Prints detonation logs when `true` |

---

## 7. Spawn Immunity (`spawn_immunity.verse`)

Grants players a configurable invulnerability window on spawn (with optional shield grant, VFX Powerup, HUD banner, audio cues, and hook triggers). Automatically cancels early if the player deals damage or fires, and cleans up timers on elimination or disconnect.

### UEFN Devices
- **Required**: None (can grant automatically on join or via Verse API)
- **Optional**: `PlayerSpawners`, `OptionalFireInputTrigger`, `OptionalVfxPowerup`, `OptionalHudMessage`, `OptionalStartAudio`, `OptionalEndAudio`, `OptionalImmunityStartedTrigger`, `OptionalImmunityEndedTrigger`, `OptionalGrantTrigger`

### Wiring Steps
1. Place `spawn_immunity_device` and add your **Player Spawner(s)** to `PlayerSpawners` (or keep `GrantOnJoin = true`).
2. *(Optional)* Assign an **Input Trigger Device** bound to Primary Fire to `OptionalFireInputTrigger` so firing immediately cancels immunity.
3. *(Optional)* Assign VFX Powerup, HUD Message, Audio Players, or hook Triggers for feedback.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `PlayerSpawners` | `[]player_spawner_device` | `array{}` | Spawners that automatically grant immunity on spawn |
| `GrantOnJoin` | `logic` | `true` | Also grants immunity to players already present / joining mid-match |
| `ImmunityDurationSeconds` | `float` | `4.0` | Default invulnerability duration in seconds |
| `CancelOnDamageDealt` | `logic` | `true` | Ends immunity early when the player damages another player |
| `IncludeShieldDamage` | `logic` | `true` | Counts shield damage toward `CancelOnDamageDealt` |
| `OptionalFireInputTrigger` | `?input_trigger_device` | `false` | Optional Fire input trigger for instant cancel on shoot |
| `CancelOnFireInput` | `logic` | `true` | Ends immunity early when `OptionalFireInputTrigger` is pressed |
| `AutoRegisterFireInput` | `logic` | `true` | Auto-registers players with `OptionalFireInputTrigger` |
| `SpawnShieldAmount` | `float` | `-1.0` | Sets player shield on grant when `>= 0.0` (`-1.0` = disabled) |
| `OptionalVfxPowerup` | `?visual_effect_powerup_device` | `false` | Optional VFX Powerup picked up on immunity start |
| `OptionalHudMessage` | `?hud_message_device` | `false` | Optional HUD banner shown while immune |
| `OptionalStartAudio` | `?audio_player_device` | `false` | Optional audio cue on immunity start |
| `OptionalEndAudio` | `?audio_player_device` | `false` | Optional audio cue on immunity end |
| `OptionalImmunityStartedTrigger` | `?trigger_device` | `false` | Trigger fired when immunity starts |
| `OptionalImmunityEndedTrigger` | `?trigger_device` | `false` | Trigger fired when immunity ends |
| `OptionalGrantTrigger` | `?trigger_device` | `false` | External Trigger that grants immunity to the triggering player |
| `DebugLog` | `logic` | `false` | Prints grant/cancel logs when `true` |

### Copy-Paste Verse Usage
```verse
@editable
SpawnImmunity : spawn_immunity_device = spawn_immunity_device{}

GrantTeleportProtection(Player : player) : void =
    SpawnImmunity.GrantImmunity(Player, ?CustomDuration := option{2.5})

CheckAndClear(Player : player) : void =
    if (SpawnImmunity.IsImmune[Player]):
        Remaining := SpawnImmunity.GetRemainingSeconds(Player)
        if (Remaining < 0.5):
            SpawnImmunity.RevokeImmunity(Player)
```

---

## 8. Timed Buff (`timed_buff.verse`)

Activates a timed class swap and/or Damage Amplifier Powerup when a player activates any of `ActivationButtons`, displays an optional HUD banner, and automatically reverts the player to `OptionalDefaultClass` when `BuffTimer` finishes.

### UEFN Devices
- **Required**: `ActivationButtons` (`[]conditional_button_device`), `BuffTimer` (`timer_device`)
- **Optional**: `OptionalBuffClass`, `OptionalDefaultClass`, `OptionalDamagePowerup`, `OptionalBuffHud`

### Wiring Steps
1. Place one or more **Conditional Buttons** and add them to `ActivationButtons`.
2. Place a **Timer Device** (`BuffTimer`) and set **Applies To: Triggering Player**.
3. Place `timed_buff_device`, wire the required devices, and assign whichever optional class/powerup/HUD devices you want.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `ActivationButtons` | `[]conditional_button_device` | `array{}` | Buttons that trigger the timed buff |
| `BuffTimer` | `timer_device` | `timer_device{}` | Per-player duration timer (set Applies To: Triggering Player) |
| `OptionalBuffClass` | `?class_and_team_selector_device` | `false` | Class applied while buff is active |
| `OptionalDefaultClass` | `?class_and_team_selector_device` | `false` | Class restored when `BuffTimer` completes |
| `OptionalDamagePowerup` | `?damage_amplifier_powerup_device` | `false` | Damage Amplifier granted on activation |
| `OptionalBuffHud` | `?hud_message_device` | `false` | HUD message displayed on activation |
| `DebugLog` | `logic` | `false` | Prints activation/expiration logs when `true` |

---

## 9. Underground Teleport (`underground_teleport.verse`)

Teleports the activating player vertically down to an underground layer using direct per-player `fort_character.TeleportTo` (zero shared teleporter devices), then automatically returns them to the surface after `DurationSeconds` or immediately when they press Secondary Signal.

### UEFN Devices
- **Required**: `signal_remote_manager_device`
- **Optional**: None

### Wiring Steps
1. Place a **Signal Remote Manager Device** and grant its Signal Remote item to players.
2. Build an underground room/floor at `UndergroundZ` (or enable `UseRelativeOffset`).
3. Place `underground_teleport_device`, assign `RemoteManager`, and tune heights, duration, and cooldown.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `RemoteManager` | `signal_remote_manager_device` | `signal_remote_manager_device{}` | Primary activates underground phase; Secondary returns early |
| `UseRelativeOffset` | `logic` | `false` | `true` drops by `-RelativeDropCm` from current Z; `false` uses exact `UndergroundZ` / `SurfaceZ` |
| `UndergroundZ` | `float` | `150.0` | Absolute Z coordinate of the underground floor |
| `SurfaceZ` | `float` | `500.0` | Absolute Z coordinate of the surface return height |
| `RelativeDropCm` | `float` | `350.0` | Vertical drop distance when `UseRelativeOffset` is `true` |
| `DurationSeconds` | `float` | `10.0` | Auto-return timer in seconds |
| `CooldownSeconds` | `float` | `15.0` | Per-player cooldown in seconds |
| `DebugLog` | `logic` | `false` | Prints phase teleport logs when `true` |
