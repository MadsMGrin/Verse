# Crate Pickup System v2 (`systems/crate_pickup_v2/`)

Drop-in upgrade to [`world_and_interactions/crate_pickup_system.verse`](../../world_and_interactions/crate_pickup_system.verse). Supports global-shared (PvP/BR) or per-player (open-world/RPG) looting, weighted loot tables, optional key/cost locks, auto-snapped Beacon waypoints, prop hiding, audiovisual FX, and independent respawn timers — all from one `@editable` array.

[← Back to Systems](../README.md) • [Main Catalog](../../README.md)

---

## 2-Minute UEFN Setup
1. Copy `systems/crate_pickup_v2/` into your UEFN project's `Content/` folder and run **Verse -> Build Verse Code**.
2. Drag **`crate_pickup_v2_device`** into your island and add entries to `Crates`.
3. **Minimal setup per crate**: assign `InteractButton` + `DefaultRewardGranter`.
4. **Upgrade any crate**:
   - Add 2+ entries to `LootPool` for weighted random rewards (overrides `DefaultRewardGranter`).
   - Switch `ClaimMode` to `PerPlayer` so every player gets their own claim & respawn timer.
   - Assign a hidden Conditional Button (`Consume Key Items = True`) to `OptionalCostChecker` for locked/keycard crates.
   - Assign `OptionalWaypoint` (auto-snaps to the button), `OptionalVisualProp`, and Audio/VFX/HUD slots.

---

## `@editable` Options

### Device (`crate_pickup_v2_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `Crates` | `[]crate_v2_entry` | `array{}` | List of configured crates |
| `AutoSnapWaypoints` | `logic` | `true` | Snaps each crate's `OptionalWaypoint` to its `InteractButton` on `OnBegin` |
| `DebugLog` | `logic` | `false` | Prints open/respawn logs when `true` |

### Per-Crate (`crate_v2_entry`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `CrateId` | `string` | `"crate_1"` | Identifier included in `OnCrateOpened` events & logs |
| `InteractButton` | `button_device` | `button_device{}` | Button players press to open the crate |
| `DefaultRewardGranter` | `?item_granter_device` | `false` | Fallback granter used when `LootPool` is empty |
| `LootPool` | `[]crate_loot_entry` | `array{}` | Optional weighted drop pool (`ItemLabel`, `Weight`, `RewardGranter`, optional Win VFX/Audio) |
| `ClaimMode` | `crate_claim_mode` | `GlobalShared` | `GlobalShared` (hides crate for all) or `PerPlayer` (independent claims per player) |
| `OptionalCostChecker` | `?conditional_button_device` | `false` | Hidden Conditional Button required & consumed to unlock the crate |
| `OptionalWaypoint` | `?beacon_device` | `false` | Waypoint beacon (disabled while globally claimed) |
| `OptionalVisualProp` | `?creative_prop` | `false` | Visual crate prop (hidden while globally claimed) |
| `OptionalOpenAudio` | `?audio_player_device` | `false` | Audio played to the opener |
| `OptionalOpenVfx` | `?vfx_spawner_device` | `false` | World VFX restarted on open |
| `OptionalLockedHud` | `?hud_message_device` | `false` | Shown if player lacks `OptionalCostChecker` items |
| `OptionalAlreadyLootedHud` | `?hud_message_device` | `false` | Shown in `PerPlayer` mode if player already looted this crate |
| `RespawnDelaySeconds` | `float` | `0.0` | Respawn timer in seconds (`0.0` = one-time claim) |

---

## Copy-Paste Verse Usage
```verse
# If you copied only `crate_pickup_v2/` into Content/, use `using { crate_pickup_v2 }`.
# If you copied the full `systems/` folder (or whole repo), use `using { systems.crate_pickup_v2 }`.
using { crate_pickup_v2 }

@editable
Crates : crate_pickup_v2_device = crate_pickup_v2_device{}

OnBegin<override>()<suspends> : void =
    Crates.OnCrateOpened.Subscribe(HandleCrateOpened)

HandleCrateOpened(Info : crate_v2_opened_info) : void =
    Print("Opened {Info.CrateId} -> {Info.RewardLabel}")

OnNewRound() : void =
    Crates.ResetAllCrates()
```
