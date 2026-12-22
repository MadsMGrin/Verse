# Mystery Box / Gacha / Egg Hatcher System (`systems/mystery_box/`)

Plug-and-play Mystery Box / Pet Egg Hatcher / Loot Spinner. Supports N independent boxes in one controller, optional cost validation, animated box prop shaking via `MoveTo`, weighted drop tables with exponential Luck scaling, per-player Pity guarantees, per-drop FX, and a built-in zero-UMG suspense spinner & color-coded rarity reveal HUD.

[← Back to Systems](../README.md) • [Main Catalog](../../README.md)

---

## 2-Minute UEFN Setup
1. Copy `systems/mystery_box/` into your UEFN project's `Content/` folder and run **Verse -> Build Verse Code**.
2. Drag **`mystery_box_system_device`** into your island and add 1+ entries to `Boxes`.
3. Per box, assign `InteractButton` and add 2+ entries to `Drops` (**ordered Common -> Rarest** so `LuckMultiplier` and `PityThreshold` target the rarest tier).
4. *(Optional)* Assign `OptionalBoxProp` (animates shaking & hopping during the spin), a hidden `OptionalCostChecker` Conditional Button (`Consume Key Items = True`), and per-drop VFX/Audio/Triggers!

---

## `@editable` Options

### Device (`mystery_box_system_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `Boxes` | `[]mystery_box_entry` | `array{}` | Configured mystery boxes / egg stands |
| `ShowRevealHud` | `logic` | `true` | Displays built-in zero-UMG suspense roll & rarity reveal banner |
| `RevealHoldSeconds` | `float` | `2.5` | How long the winning rarity banner stays visible |
| `DebugLog` | `logic` | `false` | Prints roll outcome logs when `true` |

### Per-Box (`mystery_box_entry`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `BoxId` | `string` | `"mystery_box_1"` | Identifier included in `OnBoxOpened` events |
| `BoxName` | `string` | `"Mystery Box"` | Display title shown while rolling |
| `InteractButton` | `button_device` | `button_device{}` | Button players interact with to roll |
| `OptionalCostChecker` | `?conditional_button_device` | `false` | Hidden Conditional Button checked & consumed before spinning |
| `OptionalBoxProp` | `?creative_prop` | `false` | Visual prop that shakes/hops during `SpinDurationSeconds` |
| `OptionalSpinAudio` | `?audio_player_device` | `false` | Audio played when the spin begins |
| `OptionalInsufficientHud` | `?hud_message_device` | `false` | Shown if player cannot afford `OptionalCostChecker` |
| `Drops` | `[]mystery_drop_entry` | `array{}` | Weighted reward pool (order Common -> Rarest) |
| `SpinDurationSeconds` | `float` | `2.0` | Animation duration (`0.0` = instant reveal) |
| `CooldownSeconds` | `float` | `1.0` | Per-player cooldown after the spin completes |
| `LuckMultiplier` | `float` | `0.0` | Exponential tier boost (`0.0` = raw weights; `0.25` = +25% per rarity index) |
| `PityThreshold` | `int` | `0` | Guarantees last drop in `Drops` on the Nth roll after N-1 consecutive misses per player (`0` = off) |
| `LockBoxWhileSpinning` | `logic` | `true` | Locks button while the box prop is animating |

### Per-Drop (`mystery_drop_entry`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `ItemName` | `string` | `"Reward"` | Winning item name displayed on HUD |
| `RarityLabel` | `string` | `"Common"` | Tier label (e.g. `"Rare"`, `"Epic"`, `"Mythic"`) |
| `RarityColor` | `color` | `NamedColors.White` | Accent & text color on the reveal banner |
| `Weight` | `float` | `50.0` | Relative roll weight |
| `RewardGranter` | `item_granter_device` | `item_granter_device{}` | Item Granter triggered on win |
| `OptionalWinVfx` | `?vfx_spawner_device` | `false` | Optional VFX burst for this drop (great for Mythics!) |
| `OptionalWinAudio` | `?audio_player_device` | `false` | Optional rarity fanfare audio |
| `OptionalWinTrigger` | `?trigger_device` | `false` | Optional Trigger fired with the winner |

---

## Copy-Paste Verse Usage
```verse
# If you copied only `mystery_box/` into Content/, use `using { mystery_box }`.
# If you copied the full `systems/` folder (or whole repo), use `using { systems.mystery_box }`.
using { mystery_box }

@editable
MysteryBoxes : mystery_box_system_device = mystery_box_system_device{}

OnBegin<override>()<suspends> : void =
    MysteryBoxes.OnBoxOpened.Subscribe(HandleBoxOpened)

HandleBoxOpened(Info : mystery_box_opened_info) : void =
    if (Info.RarityLabel = "Mythic"):
        Print("JACKPOT! Player pulled {Info.ItemName}!")
```
