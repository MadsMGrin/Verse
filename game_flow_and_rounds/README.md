# Game Flow & Rounds (`game_flow_and_rounds/`)

Match loops, drift-free countdown clocks, deterministic leaderboards, N-team balancing, kill/combo streaks, and array-driven random island events.

[← Back to Main Catalog](../README.md)

---

## Systems in This Folder

| File | Device / Class | Summary | Required Devices |
| --- | --- | --- | --- |
| [`countdown_clock.verse`](countdown_clock.verse) | `countdown_clock` + `countdown_clock_device` | Drift-free countdown clock (`Start`/`Pause`/`Resume`/`Reset`/`Cancel`/`AddTime`), `MM:SS` formatter & threshold callbacks | None *(optional Triggers)* |
| [`leaderboard_sorter.verse`](leaderboard_sorter.verse) | Pure functions + `leaderboard_sorter_device` | Deterministic top-N sorter for `[player]int` & `[player]float` with competition ranks (`1, 1, 3`), tie-breakers & Billboard updates | None *(optional Billboard Devices)* |
| [`match_state_machine.verse`](match_state_machine.verse) | `match_state_machine` | 4-phase round loop (`WaitingForPlayers -> Warmup -> Playing -> PostRound`) with `EndRoundEarly()` | None *(optional Teleporters)* |
| [`random_event_runner.verse`](random_event_runner.verse) | `random_event_runner_device` | Array-driven random Cinematic Sequence & Timer runner with anti-repeat | Conditional Button, Cinematic Sequences |
| [`streak_tracker.verse`](streak_tracker.verse) | `streak_tracker` + `streak_tracker_device` | Per-player streak/combo counter with auto-decay, milestone Triggers & elim/leave cleanup | None *(optional Triggers)* |
| [`team_balancer.verse`](team_balancer.verse) | `team_balancer_device` | N-team join-in-progress & disconnect balancer with accurate team counts, auto-rebalance & shuffle | Class & Team Selectors (2+) *(optional Triggers)* |

---

## 1. Countdown Clock (`countdown_clock.verse`)

Drift-free countdown and schedule clock anchored to `GetSimulationElapsedTime()` with `Start`, `Pause`, `Resume`, `TogglePause`, `Reset`, `Cancel`, `AddTime`, `MM:SS` formatting (`FormatCountdownMMSS`), precise threshold wakeups, and zero orphaned loops.

### UEFN Devices
- **Required**: None (works as pure Verse `countdown_clock{}` or as `countdown_clock_device`)
- **Optional**: `Thresholds` (`[]countdown_threshold_trigger`), `OptionalStartTrigger`, `OptionalPauseTrigger`, `OptionalResumeTrigger`, `OptionalResetTrigger`, `OptionalCancelTrigger`, `OptionalCompletedTrigger`

### Wiring Steps
1. **Zero-code**: Place `countdown_clock_device`, set `DurationSeconds`, add warning entries to `Thresholds` (e.g., `10.0` seconds + Trigger Device), and wire any Start/Pause/Resume/Reset/Cancel/Completed Triggers.
2. **Pure Verse**: Instantiate `countdown_clock{DurationSeconds := 60.0}` inside your own device.

### `@editable` Options
**Device fields (`countdown_clock_device`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `DurationSeconds` | `float` | `60.0` | Default countdown length in seconds |
| `TickIntervalSeconds` | `float` | `1.0` | Interval for `TickEvent` updates (`0.0` = thresholds/completion only) |
| `AutoStartOnBegin` | `logic` | `false` | Starts automatically on `OnBegin()` when `true` |
| `Thresholds` | `[]countdown_threshold_trigger` | `array{}` | Trigger Devices fired at specific remaining-time thresholds |
| `OptionalStartTrigger` | `?trigger_device` | `false` | Starts the clock when triggered |
| `OptionalPauseTrigger` | `?trigger_device` | `false` | Pauses the clock when triggered |
| `OptionalResumeTrigger` | `?trigger_device` | `false` | Resumes the clock when triggered |
| `OptionalResetTrigger` | `?trigger_device` | `false` | Resets the clock when triggered |
| `OptionalCancelTrigger` | `?trigger_device` | `false` | Cancels the clock when triggered |
| `OptionalCompletedTrigger` | `?trigger_device` | `false` | Fired automatically when the clock reaches `00:00` |
| `DebugLog` | `logic` | `false` | Prints state transitions when `true` |

**Threshold entry (`countdown_threshold_trigger`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `AtRemainingSeconds` | `float` | `10.0` | Remaining seconds at which to fire `TriggerDevice` |
| `Label` | `string` | `"Warning"` | Optional label passed in `countdown_threshold_info` |
| `TriggerDevice` | `trigger_device` | `trigger_device{}` | Trigger fired when the threshold is crossed |

### Copy-Paste Verse Usage
```verse
RoundClock : countdown_clock = countdown_clock{DurationSeconds := 120.0}

StartRoundTimer()<suspends> : void =
    RoundClock.AddThreshold(10.0, OnTenSecondWarning)
    RoundClock.Start()
    RoundClock.CompletedEvent.Await()
    # Round finished!

OnTenSecondWarning(Remaining : float) : void =
    Print("Warning: {FormatCountdownMMSS(Remaining)} remaining!")
```

---

## 2. Leaderboard Sorter (`leaderboard_sorter.verse`)

Deterministic top-N sorter for `[player]int` and `[player]float` score maps with stable merge sort, optional tie-breaker map (or automatic join-order tie-breaking), standard competition ranking (`1, 1, 3`), inactive player filtering (`Player.IsActive[]`), and single-summary or per-row Billboard updating.

### UEFN Devices
- **Required**: None (pure functions work standalone)
- **Optional**: `OptionalSummaryBillboard` (single multi-line `billboard_device`) and/or `RowBillboards` (`[]billboard_device`, one per rank slot)

### Wiring Steps
1. **Pure Verse**: Call `SortIntLeaderboard(Scores, ?TopN := 5)` and `UpdateIntLeaderboardBillboard(...)` directly.
2. **Device mode**: Place `leaderboard_sorter_device`, assign `OptionalSummaryBillboard` and/or `RowBillboards`, and call `SortAndDisplayInt(Scores)` or `SortAndDisplayFloat(Scores)`.

### `@editable` Options (`leaderboard_sorter_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `TopN` | `int` | `5` | Maximum number of ranked entries to return/display |
| `SortDirection` | `leaderboard_sort_direction` | `Descending` | `Descending` (highest first) or `Ascending` (lowest first, e.g. race times) |
| `FilterInactivePlayers` | `logic` | `true` | Excludes disconnected players via `Player.IsActive[]` |
| `TrackJoinOrderForTies` | `logic` | `true` | Automatically breaks exact ties deterministically by join order |
| `HeaderText` | `string` | `"TOP PLAYERS"` | Header line for `OptionalSummaryBillboard` |
| `EmptyText` | `string` | `"No players yet"` | Text shown on summary billboard when no players have scores |
| `EmptySlotText` | `string` | `"---"` | Text shown on unused `RowBillboards` slots |
| `ScoreSuffix` | `string` | `""` | Optional suffix appended to scores (e.g. `" pts"`, `"s"`) |
| `OptionalSummaryBillboard` | `?billboard_device` | `false` | Single billboard displaying all top-N lines |
| `RowBillboards` | `[]billboard_device` | `array{}` | Per-rank billboards (index 0 = #1, index 1 = #2, etc.) |
| `DebugLog` | `logic` | `false` | Prints updated entry counts when `true` |

### Copy-Paste Verse Usage
```verse
@editable
Leaderboard : leaderboard_sorter_device = leaderboard_sorter_device{}

RefreshBoard(PlayerScores : [player]int) : void =
    TopEntries := Leaderboard.SortAndDisplayInt(PlayerScores)
    if (First := TopEntries[0]):
        Print("Leader rank #{First.Rank} with score {First.Score}")
```

---

## 3. Match State Machine (`match_state_machine.verse`)

Clean 4-phase round loop (`WaitingForPlayers -> Warmup -> Playing -> PostRound`). Counts only active players, optionally aborts an active round if player count drops below `MinPlayersToStart`, and exposes `StateChangedEvent` + `EndRoundEarly()` for other devices.

### UEFN Devices
- **Required**: None
- **Optional**: `ArenaTeleporter`, `LobbyTeleporter` (`teleporter_device`)

### Wiring Steps
1. Place `match_state_machine` in your island and tune `MinPlayersToStart`, `WarmupSeconds`, `RoundDurationSeconds`, and `PostRoundSeconds`.
2. *(Optional)* Assign `ArenaTeleporter` (teleports players when `Playing` starts) and `LobbyTeleporter` (returns players at the end of `PostRound`).

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `MinPlayersToStart` | `int` | `1` | Minimum active players required to leave `WaitingForPlayers` |
| `WarmupSeconds` | `float` | `10.0` | Warmup countdown before the round begins |
| `RoundDurationSeconds` | `float` | `120.0` | Active round length in seconds |
| `PostRoundSeconds` | `float` | `8.0` | Post-round intermission before looping |
| `AbortIfUnderMinPlayers` | `logic` | `true` | Automatically ends the round if active players drop below minimum |
| `ArenaTeleporter` | `?teleporter_device` | `false` | Optional teleporter used when entering `Playing` |
| `LobbyTeleporter` | `?teleporter_device` | `false` | Optional teleporter used when returning to lobby |
| `DebugLog` | `logic` | `false` | Prints phase transitions when `true` |

### Copy-Paste Verse Usage
```verse
@editable
MatchLoop : match_state_machine = match_state_machine{}

WatchMatchState()<suspends> : void =
    loop:
        NewState := MatchLoop.StateChangedEvent.Await()
        if (NewState = match_state.Playing):
            Print("Round started — enable weapons / start scoring here")

OnLastSurvivorStanding() : void =
    MatchLoop.EndRoundEarly()
```

---

## 4. Random Event Runner (`random_event_runner.verse`)

Picks a random event from an `@editable` list when triggered, plays its Cinematic Sequence and optional Timer for `DurationSeconds`, disables the trigger button while the event is running, and re-enables cleanly afterward.

### UEFN Devices
- **Required**: `conditional_button_device` (`TriggerButton`), one or more `cinematic_sequence_device` entries in `Events`
- **Optional**: `timer_device` (`OptionalTimer` per event)

### Wiring Steps
1. Place a **Conditional Button Device** -> assign `TriggerButton`.
2. Add entries to `Events`, assigning each entry's `Sequence`, `DurationSeconds`, and optional `OptionalTimer`.

### `@editable` Options
**Device fields (`random_event_runner_device`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `TriggerButton` | `conditional_button_device` | `conditional_button_device{}` | Button that rolls and starts a random event |
| `Events` | `[]random_event_entry` | `array{}` | Pool of events to choose from |
| `AvoidImmediateRepeat` | `logic` | `true` | Prevents rolling the same event twice in a row (when 2+ events exist) |
| `DebugLog` | `logic` | `false` | Prints selected event logs when `true` |

**Per-event fields (`random_event_entry`):**
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `EventName` | `string` | `"Event"` | Friendly name for logs |
| `Sequence` | `cinematic_sequence_device` | `cinematic_sequence_device{}` | Cinematic Sequence played during the event |
| `OptionalTimer` | `?timer_device` | `false` | Optional Timer Device started with the event |
| `DurationSeconds` | `float` | `60.0` | How long the event runs before re-enabling `TriggerButton` |

---

## 5. Streak Tracker (`streak_tracker.verse`)

Per-player streak/combo counter for killstreaks, mining chains, win streaks, or timed combos. Supports optional auto-decay timeouts (canceling and restarting cleanly on every increment), `@editable` milestone threshold triggers that fire once per threshold per streak, and clean reset on elimination or disconnect.

### UEFN Devices
- **Required**: None
- **Optional**: `Milestones` (`[]streak_milestone` with `trigger_device`), `OptionalIncrementTrigger`, `OptionalResetTrigger`

### Wiring Steps
1. Place `streak_tracker_device` in your island.
2. *(Optional)* Set `DecayTimeoutSeconds > 0.0` for timed combos (leave `0.0` for non-decaying killstreaks), and add entries to `Milestones` (e.g., `Count = 3` -> UAV/VFX Trigger).
3. Enable `IncrementOnElimination = true` for automatic zero-code killstreaks, wire `OptionalIncrementTrigger` / `OptionalResetTrigger`, or call `Increment(Player)` from Verse.

### `@editable` Options (`streak_tracker_device`)
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `DecayTimeoutSeconds` | `float` | `0.0` | Seconds before an un-incremented streak decays (`0.0` = no decay) |
| `Milestones` | `[]streak_milestone` | `array{}` | `{Count, TriggerDevice}` pairs fired once per streak when reached |
| `ResetOnElimination` | `logic` | `true` | Resets a player's streak when they are eliminated |
| `IncrementOnElimination` | `logic` | `false` | Automatically increments the eliminator's streak on PvP kills |
| `OptionalIncrementTrigger` | `?trigger_device` | `false` | Zero-code Trigger that increments the triggering player's streak |
| `OptionalResetTrigger` | `?trigger_device` | `false` | Zero-code Trigger that resets the triggering player's streak |
| `DebugLog` | `logic` | `false` | Prints streak/milestone/reset logs when `true` |

### Copy-Paste Verse Usage
```verse
# Pure Verse usage (or call the same methods on streak_tracker_device):
ComboTracker : streak_tracker = streak_tracker{DecayTimeoutSeconds := 5.0}

OnOreMined(Player : player) : void =
    Current := ComboTracker.Increment(Player)
    Best := ComboTracker.GetBestStreak(Player)
```

---

## 6. Team Balancer (`team_balancer.verse`)

Keeps N teams balanced across initial lobby players, join-in-progress arrivals, and mid-match disconnects using an `@editable` array of `class_and_team_selector_device`. Tracks per-team membership and counts accurately with optional auto-rebalance on disconnect and zero-code Trigger hooks.

### UEFN Devices
- **Required**: 2+ `class_and_team_selector_device` instances in `TeamSelectors`
- **Optional**: `OptionalRebalanceTrigger`, `OptionalShuffleAllTrigger` (`trigger_device`)

### Wiring Steps
1. Place one **Class and Team Selector Device** per team (set **Team to Switch To** to Team 1, Team 2, etc.).
2. Place `team_balancer_device` and add all selectors to `TeamSelectors`.
3. In Island Settings, set **Teams** to **Custom** (or Split Evenly) and **Join in Progress** to **Spawn**.
4. *(Optional)* Enable `AutoRebalanceOnDisconnect` or wire `OptionalRebalanceTrigger` / `OptionalShuffleAllTrigger`.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `TeamSelectors` | `[]class_and_team_selector_device` | `array{}` | One Class & Team Selector per team (2+) |
| `BalanceInitialPlayersOnBegin` | `logic` | `true` | Balances all present players on `OnBegin()` |
| `ShuffleInitialPlayers` | `logic` | `true` | Randomizes initial assignment order |
| `AutoAssignJoinInProgress` | `logic` | `true` | Automatically places joining players onto the smallest team |
| `SwitchClassWithTeam` | `logic` | `false` | Also switches the player's class via the same selector |
| `RandomizeTies` | `logic` | `true` | Picks randomly among equally smallest teams |
| `AutoRebalanceOnDisconnect` | `logic` | `false` | Moves a player if a disconnect creates imbalance `> MaxTeamSizeImbalance` |
| `MaxTeamSizeImbalance` | `int` | `1` | Allowed difference between largest and smallest team before rebalancing |
| `OptionalRebalanceTrigger` | `?trigger_device` | `false` | Manually rebalances teams when triggered |
| `OptionalShuffleAllTrigger` | `?trigger_device` | `false` | Shuffles and redistributes all active players when triggered |
| `DebugLog` | `logic` | `false` | Prints team assignments & counts when `true` |

### Copy-Paste Verse Usage
```verse
@editable
TeamBalancer : team_balancer_device = team_balancer_device{}

OnNewRoundStart() : void =
    TeamBalancer.ShuffleAndRedistributeAll()

CheckTeam(Player : player) : void =
    if (TeamIdx := TeamBalancer.GetPlayerTeamIndex[Player]):
        TeamSize := TeamBalancer.GetTeamCount(TeamIdx)
```
