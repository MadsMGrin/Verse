# Economy & Progression (`economy_and_progression/`)

Currency math, passive AFK income, persistent area unlock gates, daily UTC quests & login streaks, one-time promo/secret codes, and a modular Verse Persistence starter.

[← Back to Main Catalog](../README.md)

> **Persistence Cap Note**: UEFN limits each project to **6** module-scoped persistent `weak_map` variables. Five systems below (`area_unlock_gate`, `daily_challenges`, `daily_gift`, `one_time_code_redeemer`, `persistence/`) each declare one persistent `weak_map` so they work standalone — copy only the ones you need, or consolidate their fields into a single persistable class.

---

## Systems in This Folder

| File / Subfolder | Device / Module | Summary | Required Devices |
| --- | --- | --- | --- |
| [`afk_income_zone.verse`](afk_income_zone.verse) | `afk_income_zone_device` | Passive interval income while standing in a Mutator Zone (exploit-proof enter/exit guard) | Mutator Zone *(optional Item Granter)* |
| [`area_unlock_gate.verse`](area_unlock_gate.verse) | `area_unlock_gate_device` | Persistent per-player pay-to-unlock Barrier gates (never double-charges) | Barrier, Button, hidden Conditional Button |
| [`daily_challenges.verse`](daily_challenges.verse) | `daily_challenges_device` | Persistent UTC daily quests with cumulative ("total") & high-score ("best") goals | None *(optional test Buttons)* |
| [`daily_gift.verse`](daily_gift.verse) | `daily_gift_device` | Persistent UTC daily login streak NPC with scaling rewards | Character Device *(optional Item Granter)* |
| [`economy_math.verse`](economy_math.verse) | Pure functions + `econ_example_device` | Exponential upgrade curves, bulk costs, diminishing payouts, multiplier stacking & UTC day helpers | None |
| [`one_time_code_redeemer.verse`](one_time_code_redeemer.verse) | `one_time_code_redeemer_device` | Persistent per-player claimed-ID validator for promo codes, keypads & secret switches | None *(optional Buttons, Item Granters, Triggers)* |
| [`persistence/`](persistence/README.md) | 3-file modular starter | Ready-to-extend Verse Persistence (`Money`, `XP`, `Eliminations` + Increment/Decrement/Set) | None *(optional demo Buttons)* |

---

## 1. AFK Income Zone (`afk_income_zone.verse`)

Pays players automatically at a configurable interval while standing inside a Mutator Zone. Uses a per-player generation counter so rapid enter/exit toggling can never spawn duplicate payout loops.

### UEFN Devices
- **Required**: `mutator_zone_device` (`IncomeZone`)
- **Optional**: `item_granter_device` (`OptionalItemGranter`)

### Wiring Steps
1. Place a **Mutator Zone Device** around your AFK area and assign `IncomeZone`.
2. *(Optional)* Assign `OptionalItemGranter` to grant an item stack on each payout tick.
3. Tune `RewardAmount`, `IntervalSeconds`, and `BonusMultiplier`.
4. *(Tip)* Pair with [`ui_hud/floaters.verse`](../ui_hud/floaters.verse) to pop `"+10"` floating text on each payout.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `IncomeZone` | `mutator_zone_device` | `mutator_zone_device{}` | Zone players stand in to earn passive income |
| `OptionalItemGranter` | `?item_granter_device` | `false` | Optional Item Granter triggered on each payout tick |
| `RewardAmount` | `int` | `10` | Base currency earned per tick |
| `IntervalSeconds` | `float` | `5.0` | Seconds between payouts |
| `BonusMultiplier` | `float` | `1.0` | Multiplier applied to `RewardAmount` |
| `DebugLog` | `logic` | `false` | Prints payout logs when `true` |

### Copy-Paste Verse Usage
```verse
@editable
AfkZone : afk_income_zone_device = afk_income_zone_device{}

GetPlayerAfkEarnings(Player : player) : int =
    AfkZone.GetSessionEarned(Player)
```

---

## 2. Area Unlock Gate (`area_unlock_gate.verse`)

Locks areas behind per-player Barrier Devices. Once a player pays to unlock a gate, it unlocks **only** for them (staying blocked for others) and persists across sessions via Verse Persistence. Checks unlock status before deducting currency so returning players are never double-charged.

### UEFN Devices
- **Required (per gate in `AreaGates`)**: `barrier_device`, `button_device`, hidden `conditional_button_device`
- **Optional**: `hud_message_device` (`OptionalInsufficientHud`)

### Wiring Steps
1. Place a **Barrier Device** across the zone entrance -> assign `GateBarrier`.
2. Place a **Button Device** next to the gate -> assign `InteractButton`.
3. Place a **Conditional Button Device** hidden out of reach, enable **Consume Key Items**, set your Gold/Item cost -> assign `CostChecker`.
4. Add an entry to `AreaGates` on `area_unlock_gate_device` and give each gate a unique `GateId` (e.g. `"zone_forest"`, `"zone_cave"`).

### `@editable` Options
**Device fields (`area_unlock_gate_device`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `AreaGates` | `[]unlockable_gate` | `array{}` | List of configured pay-to-unlock gates |
| `DebugLog` | `logic` | `false` | Prints unlock/purchase logs when `true` |

**Per-gate fields (`unlockable_gate`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `GateId` | `string` | `"zone_2"` | Unique persistent ID for this gate (do not rename after publishing) |
| `AreaName` | `string` | `"Forest Zone"` | Human-readable name for logs/UI |
| `GateBarrier` | `barrier_device` | `barrier_device{}` | Barrier ignored per-player once unlocked |
| `InteractButton` | `button_device` | `button_device{}` | Button players press to buy access |
| `CostChecker` | `conditional_button_device` | `conditional_button_device{}` | Hidden Conditional Button that validates & consumes the cost |
| `OptionalInsufficientHud` | `?hud_message_device` | `false` | Optional HUD message shown when the player cannot afford the gate |

---

## 3. Daily Challenges (`daily_challenges.verse`)

Deterministic UTC daily quest rotation (every player receives the same challenges on a given UTC day) backed by Verse Persistence. Supports cumulative (`"total"`) and single-run high-score (`"best"`) challenge types.

### UEFN Devices
- **Required**: None
- **Optional**: `OptionalTestProgressButton`, `OptionalShowStatusButton` (`button_device`)

### Wiring Steps
1. Place `daily_challenges_device` in your island.
2. *(Optional)* Assign `OptionalTestProgressButton` and `OptionalShowStatusButton` to test progress and status formatting.
3. Call `RecordChallengeProgress(Player, ActivityId, Amount)` from your gameplay scripts whenever a player completes an action (e.g. `"elims"`, `"coins"`).

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `OptionalTestProgressButton` | `?button_device` | `false` | Optional button to simulate challenge progress during playtests |
| `OptionalShowStatusButton` | `?button_device` | `false` | Optional button to print the player's current daily challenge status |
| `DailyChallengeCount` | `int` | `3` | Number of active challenges picked per UTC day |
| `DebugLog` | `logic` | `false` | Prints challenge progress/claim logs when `true` |

### Copy-Paste Verse Usage
```verse
@editable
DailyChallenges : daily_challenges_device = daily_challenges_device{}

OnPlayerElimination(Killer : player) : void =
    TicketsEarned := DailyChallenges.RecordChallengeProgress(Killer, "elims", 1)
    if (TicketsEarned > 0):
        # Award TicketsEarned to your player currency / pass
        StatusText := DailyChallenges.FormatDailyStatus(Killer)
```

---

## 4. Daily Gift (`daily_gift.verse`)

Players interact with an NPC once per UTC day to claim scaling login streak rewards persisted across sessions via Verse Persistence.

### UEFN Devices
- **Required**: `character_device` (enable **Interactable**)
- **Optional**: `item_granter_device` (`OptionalRewardGranter`)

### Wiring Steps
1. Place a **Character Device** and enable **Interactable** in its Details panel.
2. Place `daily_gift_device` and assign `GiftNpc`.
3. *(Optional)* Assign `OptionalRewardGranter` to also grant an item on each successful claim.
4. Tune `BaseCoins`, `BonusCoinsPerStreakDay`, `MaxStreakDays`, and `BonusTickets`.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `GiftNpc` | `character_device` | `character_device{}` | Interactable NPC players talk to for their daily gift |
| `OptionalRewardGranter` | `?item_granter_device` | `false` | Optional Item Granter fired when a claim succeeds |
| `BaseCoins` | `int` | `100` | Day-1 coin reward |
| `BonusCoinsPerStreakDay` | `int` | `50` | Extra coins added per consecutive streak day |
| `MaxStreakDays` | `int` | `7` | Streak cap before scaling plateaus |
| `BonusTickets` | `int` | `5` | Bonus tickets awarded alongside coins |
| `DebugLog` | `logic` | `false` | Prints claim/streak logs when `true` |

### Copy-Paste Verse Usage
```verse
@editable
DailyGift : daily_gift_device = daily_gift_device{}

ClaimViaCustomButton(Player : player) : void =
    Today := GetUtcDay() # From economy_math.verse
    Result := DailyGift.TryClaimDailyGift(Player, Today)
    if (Result.Claimed?):
        Print("Claimed Day {Result.StreakDay}: +{Result.CoinsAwarded} coins, +{Result.TicketsAwarded} tickets")
```

---

## 5. Economy Math (`economy_math.verse`)

Pure math library for simulators, tycoons, and progression islands — zero UEFN devices required.

### Available Functions
- `UpgradeCost(BaseCost, GrowthRate, Level)` — Exponential cost `Base * Growth^Level`
- `BulkUpgradeCost(BaseCost, GrowthRate, StartLevel, Count)` — Total cost to buy `Count` levels at once
- `ScorePayout(Score, BaseReward, ParScore, MaxRatioCap, Curve, TotalMultiplier)` — Score-to-coins payout with anti-farm cap & curve
- `StackMultipliers(Bonuses)` — Combines bonus groups: `(1 + A) * (1 + B) * ...`
- `GetUtcDay()` — Current UTC day integer (rotates at 00:00 UTC)
- `SecondsUntilNextUtcDay()` — Countdown seconds until next UTC midnight
- `PickDailyIndices(Day, PoolSize, Count)` — Deterministic daily shop/quest rotation indices

### `@editable` Options (`econ_example_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `RunExampleOnStart` | `logic` | `false` | Runs sample math printouts on game start when `true` |

### Copy-Paste Verse Usage
```verse
NextLevelCost := UpgradeCost(100.0, 1.15, CurrentLevel)
BuyTenCost := BulkUpgradeCost(100.0, 1.15, CurrentLevel, 10)
TotalMult := StackMultipliers(array{0.25, 0.50}) # 1.25 * 1.50 = 1.875
Coins := ScorePayout(Score, 50.0, 1000.0, 3.0, 0.85, TotalMult)
DailyShopSlots := PickDailyIndices(GetUtcDay(), 20, 4)
```

---

## 6. One-Time Code Redeemer (`one_time_code_redeemer.verse`)

Persistent per-player claimed-ID validator backed by Verse Persistence. Guarantees each player can redeem a given code ID at most once across sessions, with case-insensitive matching, whitespace trimming, optional allow-list restriction, and zero-code button/reward wiring.

### UEFN Devices
- **Required**: None
- **Optional**: Per-code `button_device`, `item_granter_device`, `trigger_device`s, plus global `OptionalGlobalRedeemedTrigger`, `OptionalGlobalAlreadyClaimedTrigger`, `OptionalGlobalInvalidTrigger`

### Wiring Steps
1. Place `one_time_code_redeemer_device` in your island.
2. **Zero-code mode**: Add entries to `ConfiguredCodes` with a `CodeId`, optional `OptionalTriggerButton` (e.g., hidden switch), and `OptionalRewardGranter` / `OptionalOnRedeemedTrigger`. Enable `RestrictToConfiguredCodes` if only listed codes should be valid.
3. **Verse mode**: Call `TryRedeem(Player, "SECRET-42")` from any keypad, UI, or puzzle script.

### `@editable` Options
**Device fields (`one_time_code_redeemer_device`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `CaseInsensitive` | `logic` | `true` | Normalizes codes to lowercase before checking/saving |
| `TrimWhitespace` | `logic` | `true` | Trims leading/trailing whitespace (spaces, tabs, newlines) before checking/saving |
| `RestrictToConfiguredCodes` | `logic` | `false` | Rejects any code not listed and enabled in `ConfiguredCodes` |
| `ConfiguredCodes` | `[]one_time_code_entry` | `array{}` | Optional allow-list and zero-code button/reward bindings |
| `OptionalGlobalRedeemedTrigger` | `?trigger_device` | `false` | Fired whenever any code is successfully redeemed |
| `OptionalGlobalAlreadyClaimedTrigger` | `?trigger_device` | `false` | Fired whenever a player tries to re-claim a code |
| `OptionalGlobalInvalidTrigger` | `?trigger_device` | `false` | Fired whenever an invalid or disabled code is submitted |
| `DebugLog` | `logic` | `false` | Prints redemption logs when `true` |

**Per-code entry fields (`one_time_code_entry`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `CodeId` | `string` | `""` | Unique code string (e.g. `"SECRET-42"`) |
| `Enabled` | `logic` | `true` | Toggle a promo code on or off without deleting it |
| `OptionalTriggerButton` | `?button_device` | `false` | Button that automatically attempts to redeem this `CodeId` |
| `OptionalRewardGranter` | `?item_granter_device` | `false` | Item Granter triggered on first successful redeem |
| `OptionalOnRedeemedTrigger` | `?trigger_device` | `false` | Trigger fired on first successful redeem |
| `OptionalOnAlreadyClaimedTrigger` | `?trigger_device` | `false` | Trigger fired if the player already claimed this code |

### Copy-Paste Verse Usage
```verse
@editable
CodeRedeemer : one_time_code_redeemer_device = one_time_code_redeemer_device{}

OnKeypadSubmitted(Player : player, EnteredCode : string) : void =
    Result := CodeRedeemer.TryRedeem(Player, EnteredCode)
    if (Result.Success?):
        # First-time claim succeeded! Grant your reward here.
        Total := Result.TotalClaimed
```

---

## 7. Modular Persistence Starter (`persistence/`)

See [`persistence/README.md`](persistence/README.md) for full documentation on the 3-file `player_persistence_service` architecture (`Money`, `XP`, `Eliminations`).
