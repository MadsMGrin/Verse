# Hardpoint / King of the Hill Capture System (`systems/koth_capture/`)

Plug-and-play capture point director supporting both **Rotating Hardpoint** (cycles hills on a timer, auto-toggling beacons) and **Domination** (all hills active simultaneously). Includes multi-player capture speed scaling, automatic Contested pause, optional rising Flag Props that visually track `0% -> 100%`, team scoring, and a built-in zero-UMG top-center HUD bar.

[← Back to Systems](../README.md) • [Main Catalog](../../README.md)

---

## 2-Minute UEFN Setup
1. Copy `systems/koth_capture/` into your UEFN project's `Content/` folder and run **Verse -> Build Verse Code**.
2. Drag **`koth_capture_system_device`** into your island and add 1+ entries to `Hills`.
3. Per hill, assign `OptionalCenterProp` (or `OptionalBeacon`) and set `CaptureRadiusCm`. Optionally assign `OptionalFlagProp` — it rises smoothly up `FlagRiseHeightCm` as capture progresses!
4. Choose `Mode` (`RotatingHardpoint` or `Domination`), tune `CaptureSeconds`, `HillDurationSeconds`, and `PointsToWin`, and play immediately.

---

## `@editable` Options

### Device (`koth_capture_system_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `Hills` | `[]koth_hill_entry` | `array{}` | Configured capture points |
| `Mode` | `koth_mode` | `RotatingHardpoint` | `RotatingHardpoint` (1 hill active at a time) or `Domination` (all hills active) |
| `CaptureSeconds` | `float` | `6.0` | Seconds for 1 player to fill a hill from 0% to 100% |
| `DecaySeconds` | `float` | `12.0` | Decay time for unowned progress when empty (`0.0` = disabled) |
| `MultiPlayerSpeedBonus` | `float` | `0.5` | Extra capture speed per additional teammate on point (`0.5` = +50%) |
| `HillDurationSeconds` | `float` | `60.0` | Rotation interval in `RotatingHardpoint` mode |
| `ScoreTickSeconds` | `float` | `1.0` | Interval between score ticks for the owning team |
| `PointsPerTick` | `int` | `1` | Points awarded per score tick |
| `PointsToWin` | `int` | `100` | Score target to trigger `OnMatchWon` / `OptionalMatchWinTrigger` (`0` = endless) |
| `TickIntervalSeconds` | `float` | `0.15` | Capture evaluation tick interval |
| `ShowHud` | `logic` | `true` | Renders built-in zero-UMG top-center hill progress & score HUD |
| `OptionalMatchWinTrigger` | `?trigger_device` | `false` | Trigger fired when a team reaches `PointsToWin` |
| `DebugLog` | `logic` | `false` | Prints capture/rotation/win logs when `true` |

### Per-Hill (`koth_hill_entry`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `HillName` | `string` | `"Hill A"` | Display name shown on HUD & logs |
| `OptionalCenterProp` | `?creative_prop` | `false` | Prop marking hill center (falls back to Beacon or device location) |
| `CaptureRadiusCm` | `float` | `350.0` | Capture zone radius in cm |
| `Use2DDistance` | `logic` | `true` | Ignores height difference (cylinder check) when `true` |
| `OptionalBeacon` | `?beacon_device` | `false` | Auto-enabled only while this hill is active |
| `OptionalFlagProp` | `?creative_prop` | `false` | Prop that rises `FlagRiseHeightCm` proportionally to capture progress |
| `FlagRiseHeightCm` | `float` | `250.0` | Vertical travel distance of `OptionalFlagProp` |
| `OptionalCapturedTrigger` | `?trigger_device` | `false` | Trigger fired when a team captures this hill |
| `OptionalContestedTrigger` | `?trigger_device` | `false` | Trigger fired when this hill enters Contested state |
| `OptionalCapturedAudio` | `?audio_player_device` | `false` | Global audio cue played on capture |

---

## Copy-Paste Verse Usage
```verse
# If you copied only `koth_capture/` into Content/, use `using { koth_capture }`.
# If you copied the full `systems/` folder (or whole repo), use `using { systems.koth_capture }`.
using { koth_capture }

@editable
Koth : koth_capture_system_device = koth_capture_system_device{}

OnBegin<override>()<suspends> : void =
    Koth.OnHillCaptured.Subscribe(HandleCaptured)
    Koth.OnMatchWon.Subscribe(HandleMatchWon)

HandleCaptured(Info : koth_capture_info) : void =
    Print("{Info.HillName} captured by Team {Info.TeamIndex}")

HandleMatchWon(Info : koth_score_info) : void =
    Print("Team {Info.TeamIndex} won ({Info.Score}/{Info.PointsToWin})!")
```
