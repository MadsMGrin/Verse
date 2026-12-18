# UI & HUD Widgets (`ui_hud/`)

Pure-Verse HUD widgets with **zero UMG assets required** — drop a file into your project and render floating combat/reward text, smooth animated progress bars, and queued toast banners directly on players' screens.

[← Back to Main Catalog](../README.md)

---

## Systems in This Folder

| File | Key Symbols | Summary | Required Devices |
| --- | --- | --- | --- |
| [`floaters.verse`](floaters.verse) | `ShowFloater(...)` + `floater_example_device` | Rising, ease-out, fading floating combat/reward text (`"+50 Coins"`, `"CRIT 120!"`) | None *(optional test Button)* |
| [`progress_bar_hud.verse`](progress_bar_hud.verse) | `progress_bar_hud` + `progress_bar_hud_device` | Smooth pure-Verse HUD progress bar for XP, stamina, boss HP & capture meters with color thresholds | None *(optional Demo Button)* |
| [`toasts.verse`](toasts.verse) | `ShowToast(...)` + `toast_example_device` | Queued top-center notification banners with fade-in/out & max-visible cap | None *(optional test Button)* |

---

## 1. Floating Combat / Reward Text (`floaters.verse`)

Spawns rising, ease-out, fading floating text labels centered relative to a player's HUD (aspect-ratio independent, zero UMG setup). Automatically prunes inactive players and exposes `RemovePlayerFloaterLayer(Player)` for explicit disconnect cleanup.

### UEFN Devices
- **Required**: None
- **Optional**: `OptionalTestButton` (`button_device` on `floater_example_device`)

### Wiring Steps
1. Drop `floaters.verse` into your project and call `ShowFloater(Player, Text, TextColor)` from any script.
2. *(Optional preview)* Place `floater_example_device` and assign `OptionalTestButton`.

### `@editable` Options (`floater_example_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `OptionalTestButton` | `?button_device` | `false` | Optional button to preview sample floaters in-game |

### Copy-Paste Verse Usage
```verse
using { /Verse.org/Colors }

OnCoinsEarned(Player : player, Amount : int) : void =
    ShowFloater(Player, "+{Amount} Coins", NamedColors.Gold)

OnCritHit(Player : player, Damage : int) : void =
    ShowFloater(Player, "CRIT {Damage}!", NamedColors.Crimson)
```

---

## 2. Progress Bar HUD (`progress_bar_hud.verse`)

Reusable pure-Verse HUD progress bar for XP, stamina, boss HP, capture meters, or shield charge. Safely clamps `0..1` (handling `<= 0` max, negative inputs, and `NaN`), animates fill transitions smoothly without task leaks, supports color thresholds, and cleans up automatically on `PlayerRemovedEvent`.

### UEFN Devices
- **Required**: None
- **Optional**: `OptionalDemoButton` (`button_device`)

### Wiring Steps
1. Place `progress_bar_hud_device` in your island and customize size, screen anchor/offset, colors, and optional `ColorThresholds` (e.g., `<= 0.25` Crimson, `<= 0.55` Gold).
2. Reference it from any Verse script via `@editable BossBar : progress_bar_hud_device = progress_bar_hud_device{}`.
3. *(Optional)* Assign `OptionalDemoButton` to cycle sample fill values in-game with zero code.

### `@editable` Options (`progress_bar_hud_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `BarWidth` | `float` | `380.0` | Bar width in pixels |
| `BarHeight` | `float` | `22.0` | Bar height in pixels |
| `AnchorPosition` | `vector2` | `(0.5, 0.0)` | Normalized screen anchor (`0.5, 0.0` = top-center) |
| `Alignment` | `vector2` | `(0.5, 0.0)` | Widget pivot alignment |
| `ScreenOffset` | `vector2` | `(0.0, 42.0)` | Pixel offset from `AnchorPosition` |
| `DefaultFillColor` | `color` | `NamedColors.DodgerBlue` | Default fill color when no threshold matches |
| `TrackBackgroundColor` | `color` | `(0.06, 0.07, 0.10)` | Empty bar track background color |
| `FrameBackgroundColor` | `color` | `(0.10, 0.12, 0.16)` | Outer frame color |
| `LabelTextColor` | `color` | `NamedColors.White` | Color of the bar label and readout |
| `ColorThresholds` | `[]progress_bar_color_threshold` | `array{}` | `{MaxFraction, BarColor}` rules evaluated from lowest threshold upward |
| `SmoothTransitionSeconds` | `float` | `0.2` | Fill animation duration in seconds (`0.0` = instant) |
| `ShowNumericReadout` | `logic` | `true` | Shows numeric value on the bar |
| `ShowAsPercent` | `logic` | `false` | Displays readout as percentage (`75%`) instead of `Current / Max` |
| `OptionalDemoButton` | `?button_device` | `false` | Optional button to cycle demo values |
| `DebugLog` | `logic` | `false` | Prints progress updates when `true` |

### Copy-Paste Verse Usage
```verse
@editable
BossBar : progress_bar_hud_device = progress_bar_hud_device{}

UpdateBossHp(Players : []player, CurrentHp : float, MaxHp : float) : void =
    for (Player : Players):
        BossBar.SetProgress(Player, CurrentHp, MaxHp, "Boss HP")

HideBossHp(Players : []player) : void =
    for (Player : Players):
        BossBar.Hide(Player)
```

---

## 3. Queued Toast Notifications (`toasts.verse`)

Displays sleek, queued top-center notification banners with fade-in/out and a max-visible cap (`ToastMaxVisible = 3`, `ToastHoldSeconds = 3.0`, editable as top-of-file constants) — zero UMG assets required. Automatically halts queue playback on disconnect and exposes `RemovePlayerToaster(Player)` for explicit cleanup.

### UEFN Devices
- **Required**: None
- **Optional**: `OptionalTestButton` (`button_device` on `toast_example_device`)

### Wiring Steps
1. Drop `toasts.verse` into your project and call `ShowToast(Player, Title, Body, AccentColor)` from any script.
2. *(Optional preview)* Place `toast_example_device` and assign `OptionalTestButton`.

### `@editable` Options (`toast_example_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `OptionalTestButton` | `?button_device` | `false` | Optional button to preview sample toast banners in-game |

### Copy-Paste Verse Usage
```verse
using { /Verse.org/Colors }

OnLevelUp(Player : player, NewLevel : int) : void =
    ShowToast(Player, "Level {NewLevel}!", "+250 Bonus Coins", NamedColors.Gold)
```
