# Core Utilities (`core_utilities/`)

Lightweight, zero-device Verse building blocks used across almost every genre: per-player cooldowns, large number formatting, and weighted RNG with luck scaling and pity guarantees.

[← Back to Main Catalog](../README.md)

---

## Systems in This Folder

| File | Key Symbols | Summary | Required Devices |
| --- | --- | --- | --- |
| [`cooldown_manager.verse`](cooldown_manager.verse) | `cooldown_manager` + `cooldown_example_device` | Per-player ability cooldown class with `TryUse[Player]` & disconnect cleanup | None *(optional test Button)* |
| [`number_formatter.verse`](number_formatter.verse) | `FormatShortNumber`, `FormatShortFloat`, `FormatWithCommas` | Formats large simulator/tycoon numbers (`1.3K`, `4.5M`, `1.5Sp`, `4,500,000`) | None |
| [`weighted_rng.verse`](weighted_rng.verse) | `PickWeightedIndex`, `RollWeighted`, `RollWeightedWithLuck`, `rng_example_device` | Weighted drop tables with exponential luck scaling & per-player pity guarantee | None *(optional test Button)* |

---

## 1. Cooldown Manager (`cooldown_manager.verse`)

Reusable, zero-device per-player cooldown tracker for abilities, buttons, and actions. Guard any action with `if (Cooldown.TryUse[Player])` and call `RemovePlayer(LeavingPlayer)` on `PlayerRemovedEvent`.

### UEFN Devices
- **Required**: None
- **Optional (demo device)**: `OptionalAbilityButton` (`button_device`)

### `@editable` Options (`cooldown_example_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `OptionalAbilityButton` | `?button_device` | `false` | Optional button to test cooldown rejection & remaining time |
| `AbilityCooldownSeconds` | `float` | `5.0` | Cooldown duration in seconds |

### Copy-Paste Verse Usage
```verse
DashCooldown : cooldown_manager = cooldown_manager{DurationSeconds := 4.0}

OnAbilityPressed(Player : player) : void =
    if (DashCooldown.TryUse[Player]):
        Print("Dash activated!")
    else:
        Remaining := DashCooldown.GetRemainingSeconds(Player)
        Print("Ready in {Remaining}s")

OnPlayerLeft(LeavingPlayer : player) : void =
    DashCooldown.RemovePlayer(LeavingPlayer)
```

---

## 2. Number Formatter (`number_formatter.verse`)

Formats large simulator, tycoon, and leaderboard numbers cleanly for HUDs, Billboards, and UI text.

### Available Functions
- `FormatShortNumber(Amount : int)` — e.g. `1250 -> "1.3K"`, `4500000 -> "4.5M"`
- `FormatShortFloat(Amount : float)` — supports huge floats up through `Vg` (e.g. `1.5e24 -> "1.5Sp"`)
- `FormatWithCommas(Amount : int)` — e.g. `4500000 -> "4,500,000"`

### `@editable` Options (`number_formatter_example`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `RunExampleOnStart` | `logic` | `false` | Prints sample formatted strings on game start when `true` |

### Copy-Paste Verse Usage
```verse
ShortCoins := FormatShortNumber(4500000)   # "4.5M"
ExactCoins := FormatWithCommas(4500000)    # "4,500,000"
HugeValue  := FormatShortFloat(1.5e24)     # "1.5Sp"
```

---

## 3. Weighted RNG, Luck & Pity (`weighted_rng.verse`)

Weighted drop-table toolkit for loot crates, eggs, gacha machines, and mystery boxes, with exponential luck scaling (`RollWeightedWithLuck`) and a drop-in per-player pity counter (`rng_example_device.RollWithPity`).

### UEFN Devices
- **Required**: None
- **Optional (demo device)**: `OptionalTestButton` (`button_device`)

### `@editable` Options (`rng_example_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `OptionalTestButton` | `?button_device` | `false` | Optional button to roll the demo loot table in-game |
| `LuckBonus` | `float` | `0.0` | Additive luck bonus boosting rarer drop weights (`0.0` = neutral; scales by `(1 + Luck)^TierIndex`) |
| `PityThreshold` | `int` | `10` | Guarantees the rarest tier on the Nth roll (after `N - 1` consecutive non-rarest rolls) |

### Copy-Paste Verse Usage
```verse
LootTable : []weighted_entry = array{
    weighted_entry{Id := "Common",    Weight := 70.0},
    weighted_entry{Id := "Rare",      Weight := 25.0},
    weighted_entry{Id := "Legendary", Weight := 5.0}
}

OpenCrate(PlayerLuck : float) : string =
    RollWeightedWithLuck(LootTable, PlayerLuck)
```
