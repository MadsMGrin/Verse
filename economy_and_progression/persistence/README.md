# Modular Player Persistence (`economy_and_progression/persistence/`)

A clean 3-file Verse Persistence starter separating **data schema**, **service API**, and **demo device** so you can drop all 3 files into your project and extend `player_stats_record` as your island grows.

[← Back to Economy & Progression](../README.md) · [← Main Catalog](../../README.md)

---

## Files in This Subfolder

| File | Role | Key Symbols |
| --- | --- | --- |
| [`persistence_types.verse`](persistence_types.verse) | Persistable schema, `weak_map` storage & enums | `player_stats_record`, `player_stat_key`, `stat_operation`, `StatKeyToString` |
| [`persistence_service.verse`](persistence_service.verse) | Reusable service API for reading & mutating stats | `player_persistence_service` (`InitializePlayer`, `GetRecord`, `GetStat`, `ModifyStat`, `ResetPlayer`) |
| [`persistence_example_device.verse`](persistence_example_device.verse) | Drop-in 4-button test harness | `persistence_example_device` |

> **Important UEFN Persistence Rule**: Once your island is published, you may **add** new fields with default values to `player_stats_record`, but **never remove or change the type** of an existing `<persistable>` field.

---

## UEFN Devices
- **Required**: None (the service works purely from Verse)
- **Optional (for `persistence_example_device`)**: Up to 4 `button_device` instances to test Increment, Decrement, Set, and Read across sessions

## Wiring Steps
1. Copy all 3 files in `persistence/` into the same folder in your UEFN project (they share a Verse module).
2. *(Optional demo)* Place `persistence_example_device` in your island and assign up to 4 Button Devices to test saving/loading `Money`.
3. In your own game manager device, instantiate `StatsService : player_persistence_service = player_persistence_service{}` and call `InitializePlayer(Player)` for existing and joining players.

## `@editable` Options (`persistence_example_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `OptionalIncrementButton` | `?button_device` | `false` | Adds `Money` on press |
| `OptionalDecrementButton` | `?button_device` | `false` | Subtracts `Money` (clamped at 0) on press |
| `OptionalSetButton` | `?button_device` | `false` | Sets `Money` to a fixed value on press |
| `OptionalShowStatsButton` | `?button_device` | `false` | Prints the player's current persisted stats |

## Copy-Paste Verse Usage
```verse
# Inside a device in the same folder (or after `using { economy_and_progression.persistence }` / `using { persistence }`):
StatsService : player_persistence_service = player_persistence_service{}

OnPlayerJoined(Player : player) : void =
    StatsService.InitializePlayer(Player)

AwardElimination(Killer : agent) : void =
    NewMoney := StatsService.ModifyStat(Killer, player_stat_key.Money, stat_operation.Increment, 50)
    NewElims := StatsService.ModifyStat(Killer, player_stat_key.Eliminations, stat_operation.Increment, 1)

TrySpendMoney(Buyer : agent, Cost : int) : logic =
    Current := StatsService.GetStat(Buyer, player_stat_key.Money)
    if (Current >= Cost):
        StatsService.ModifyStat(Buyer, player_stat_key.Money, stat_operation.Decrement, Cost)
        return true
    return false
```
