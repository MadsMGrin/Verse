using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /Verse.org/Verse }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# STAT MODIFIER STACK (SOURCE-KEYED BUFF / MULTIPLIER STACK)
# ============================================================================
# Per-player, source-keyed buff/multiplier stack. Prevents overlapping boosts
# (speed, damage, VIP, limited-time events, consumables) from clobbering each
# other when one is refreshed or expires.
#
# Key features:
#   - Source-keyed: adding "speed_potion" twice refreshes it instead of
#     infinitely stacking, while "vip" and "double_xp_event" stack cleanly.
#   - Race-safe timed expiry: each write stamps a generation token so an older
#     timer can never remove a refreshed or re-applied modifier.
#   - Multiplicative (1.5x * 2.0x = 3.0x) or Additive (1.0 + 0.5 + 1.0 = 2.5x).
#   - Subscribeable `MultiplierChangedEvent` so devices update only on change.
#   - Clean `RemovePlayer(Player)` hook for `PlayerRemovedEvent`.
#
# UEFN Setup:
#   1. Instantiate `stat_modifier_stack{}` inside your own device:
#        var DamageStack : stat_modifier_stack = stat_modifier_stack{}
#      Call `DamageStack.AddModifier(Player, "vip", 1.25)` and
#      `DamageStack.AddModifier(Player, "rage", 1.5, ?Duration := option{10.0})`,
#      read `DamageStack.GetTotalMultiplier(Player)`, and call
#      `DamageStack.RemovePlayer(LeavingPlayer)` on `PlayerRemovedEvent`.
#   2. Optional: place `stat_modifier_example_device` in your island and bind
#      the optional Button Devices to test overlapping permanent + timed buffs.
# ============================================================================

# Stacking mode for `stat_modifier_stack`:
#   - Multiplicative: multiplies all active values together (`1.5 * 2.0 = 3.0x`).
#   - Additive: takes multiplier-form values (e.g. `1.5` = `+50%`) and sums `(Value - 1.0)` onto `BaseMultiplier`.
stat_modifier_mode<public> := enum:
    Multiplicative
    Additive

stat_modifier_changed_info<public> := struct:
    Player<public> : player
    TotalMultiplier<public> : float
    ChangedSourceId<public> : string

stat_modifier_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:stat_modifier_changed_info) : void}

stat_modifier_signal_handle<internal> := class(cancelable):
    Owner<public> : stat_modifier_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

stat_modifier_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []stat_modifier_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:stat_modifier_changed_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := stat_modifier_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        stat_modifier_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : stat_modifier_changed_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []stat_modifier_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

stat_modifier_entry<internal> := struct:
    SourceId<public> : string
    Value<public> : float
    Token<public> : int
    ExpiresAt<public> : ?float = false

stat_modifier_player_record<internal> := class:
    var Entries<public> : [string]stat_modifier_entry = map{}

stat_modifier_stack<public> := class:

    BaseMultiplier<public> : float = 1.0
    MinMultiplier<public> : float = 0.0
    MaxMultiplier<public> : ?float = false
    StackMode<public> : stat_modifier_mode = stat_modifier_mode.Multiplicative

    MultiplierChangedEvent<public> : stat_modifier_signal = stat_modifier_signal{}

    var RecordsByPlayer<private> : [player]stat_modifier_player_record = map{}
    var NextToken<private> : int = 1

    # Adds or replaces a modifier keyed by SourceId for Player.
    # Pass `?Duration := option{Seconds}` for a timed buff that auto-removes.
    # Returns the player's new total multiplier.
    AddModifier<public>(Player : player, SourceId : string, Value : float, ?Duration : ?float = false) : float =
        if (DurationSeconds := Duration?):
            if (DurationSeconds <= 0.0):
                return RemoveModifier(Player, SourceId)

        Record := GetOrCreateRecord(Player)
        Token := NextToken
        set NextToken += 1

        var ExpiresAt : ?float = false
        if (DurationSeconds := Duration?):
            set ExpiresAt = option{GetSimulationElapsedTime() + DurationSeconds}

        Entry := stat_modifier_entry{
            SourceId := SourceId
            Value := Value
            Token := Token
            ExpiresAt := ExpiresAt
        }
        if (set Record.Entries[SourceId] = Entry) {}

        if (DurationSeconds := Duration?):
            spawn { ExpireModifierAfter(Player, SourceId, Token, DurationSeconds) }

        Total := GetTotalMultiplier(Player)
        MultiplierChangedEvent.Emit(stat_modifier_changed_info{
            Player := Player
            TotalMultiplier := Total
            ChangedSourceId := SourceId
        })
        return Total

    # Removes a specific SourceId modifier from Player (if present) and returns
    # the player's updated total multiplier.
    RemoveModifier<public>(Player : player, SourceId : string) : float =
        var Removed : logic = false
        if (Record := RecordsByPlayer[Player]):
            if (Record.Entries[SourceId]):
                var Remaining : [string]stat_modifier_entry = map{}
                for (Key -> Entry : Record.Entries, Key <> SourceId):
                    if (set Remaining[Key] = Entry) {}
                set Record.Entries = Remaining
                set Removed = true

        Total := GetTotalMultiplier(Player)
        if (Removed?):
            MultiplierChangedEvent.Emit(stat_modifier_changed_info{
                Player := Player
                TotalMultiplier := Total
                ChangedSourceId := SourceId
            })
        return Total

    # Computes the combined multiplier across all active (non-expired) sources.
    GetTotalMultiplier<public>(Player : player)<transacts> : float =
        Now := GetSimulationElapsedTime()
        var Total : float = BaseMultiplier

        if (Record := RecordsByPlayer[Player]):
            case (StackMode):
                stat_modifier_mode.Multiplicative =>
                    for (Entry : Record.Entries):
                        if (not IsEntryExpired[Entry, Now]):
                            set Total *= Entry.Value
                stat_modifier_mode.Additive =>
                    for (Entry : Record.Entries):
                        if (not IsEntryExpired[Entry, Now]):
                            set Total += (Entry.Value - 1.0)

        if (Total < MinMultiplier):
            set Total = MinMultiplier
        if (MaxVal := MaxMultiplier?, Total > MaxVal):
            set Total = MaxVal
        return Total

    HasModifier<public>(Player : player, SourceId : string)<decides><transacts> : void =
        Now := GetSimulationElapsedTime()
        Record := RecordsByPlayer[Player]
        Entry := Record.Entries[SourceId]
        not IsEntryExpired[Entry, Now]

    GetModifierValue<public>(Player : player, SourceId : string)<decides><transacts> : float =
        Now := GetSimulationElapsedTime()
        Record := RecordsByPlayer[Player]
        Entry := Record.Entries[SourceId]
        not IsEntryExpired[Entry, Now]
        Entry.Value

    # Returns remaining seconds for a timed modifier, or 0.0 if permanent/missing/expired.
    GetRemainingDuration<public>(Player : player, SourceId : string)<transacts> : float =
        Now := GetSimulationElapsedTime()
        if (
            Record := RecordsByPlayer[Player]
            Entry := Record.Entries[SourceId]
            ExpiresAt := Entry.ExpiresAt?
        ):
            Remaining := ExpiresAt - Now
            if (Remaining > 0.0):
                return Remaining
        return 0.0

    GetActiveModifierCount<public>(Player : player)<transacts> : int =
        Now := GetSimulationElapsedTime()
        var Count : int = 0
        if (Record := RecordsByPlayer[Player]):
            for (Entry : Record.Entries):
                if (not IsEntryExpired[Entry, Now]):
                    set Count += 1
        return Count

    # Removes all active modifiers for Player and emits a change event if any were cleared.
    ClearPlayerModifiers<public>(Player : player) : void =
        if (Record := RecordsByPlayer[Player], Record.Entries.Length > 0):
            set Record.Entries = map{}
            Total := GetTotalMultiplier(Player)
            MultiplierChangedEvent.Emit(stat_modifier_changed_info{
                Player := Player
                TotalMultiplier := Total
                ChangedSourceId := ""
            })

    # Call from PlayerRemovedEvent to clean up per-player state with zero leaks.
    RemovePlayer<public>(LeavingPlayer : player) : void =
        var Remaining : [player]stat_modifier_player_record = map{}
        for (Key -> Val : RecordsByPlayer, Key <> LeavingPlayer):
            if (set Remaining[Key] = Val) {}
        set RecordsByPlayer = Remaining

    IsEntryExpired<private>(Entry : stat_modifier_entry, Now : float)<decides><transacts> : void =
        ExpiresAt := Entry.ExpiresAt?
        Now >= ExpiresAt

    GetOrCreateRecord<private>(Player : player) : stat_modifier_player_record =
        if (Existing := RecordsByPlayer[Player]):
            return Existing
        Created := stat_modifier_player_record{}
        if (set RecordsByPlayer[Player] = Created) {}
        return Created

    ExpireModifierAfter<private>(Player : player, SourceId : string, ExpectedToken : int, DurationSeconds : float)<suspends> : void =
        Sleep(DurationSeconds)
        var Expired : logic = false
        if (
            Record := RecordsByPlayer[Player]
            Entry := Record.Entries[SourceId]
            Entry.Token = ExpectedToken
        ):
            var Remaining : [string]stat_modifier_entry = map{}
            for (Key -> Current : Record.Entries, Key <> SourceId):
                if (set Remaining[Key] = Current) {}
            set Record.Entries = Remaining
            set Expired = true

        if (Expired?):
            Total := GetTotalMultiplier(Player)
            MultiplierChangedEvent.Emit(stat_modifier_changed_info{
                Player := Player
                TotalMultiplier := Total
                ChangedSourceId := SourceId
            })

stat_modifier_example_device<public> := class(creative_device):

    @editable
    OptionalVipToggleButton : ?button_device = false

    @editable
    OptionalTimedBoostButton : ?button_device = false

    @editable
    OptionalEventBoostButton : ?button_device = false

    @editable
    VipMultiplier : float = 1.5

    @editable
    TimedBoostMultiplier : float = 2.0

    @editable
    TimedBoostDurationSeconds : float = 5.0

    @editable
    EventBoostMultiplier : float = 1.25

    @editable
    EventBoostDurationSeconds : float = 10.0

    @editable
    DebugLog : logic = false

    var RewardMultiplierStack<public> : stat_modifier_stack = stat_modifier_stack{
        BaseMultiplier := 1.0
        MinMultiplier := 0.1
        StackMode := stat_modifier_mode.Multiplicative
    }
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved),
            RewardMultiplierStack.MultiplierChangedEvent.Subscribe(OnMultiplierChanged)
        }

        if (Btn := OptionalVipToggleButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnVipToggled)}
        if (Btn := OptionalTimedBoostButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnTimedBoostPressed)}
        if (Btn := OptionalEventBoostButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnEventBoostPressed)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        RewardMultiplierStack.MultiplierChangedEvent.Clear()

    OnPlayerRemoved(LeavingPlayer : player) : void =
        RewardMultiplierStack.RemovePlayer(LeavingPlayer)

    OnMultiplierChanged(Info : stat_modifier_changed_info) : void =
        if (DebugLog?):
            ActiveCount := RewardMultiplierStack.GetActiveModifierCount(Info.Player)
            Print("[stat_modifier_stack] Source '{Info.ChangedSourceId}' updated -> Total: {Info.TotalMultiplier}x ({ActiveCount} active)")

    OnVipToggled(Agent : agent) : void =
        if (Player := player[Agent]):
            if (RewardMultiplierStack.HasModifier[Player, "vip"]):
                Total := RewardMultiplierStack.RemoveModifier(Player, "vip")
                if (DebugLog?):
                    Print("[stat_modifier_stack] VIP removed -> Total: {Total}x")
            else:
                Total := RewardMultiplierStack.AddModifier(Player, "vip", VipMultiplier)
                if (DebugLog?):
                    Print("[stat_modifier_stack] VIP added ({VipMultiplier}x) -> Total: {Total}x")

    OnTimedBoostPressed(Agent : agent) : void =
        if (Player := player[Agent]):
            Total := RewardMultiplierStack.AddModifier(
                Player,
                "timed_boost",
                TimedBoostMultiplier,
                ?Duration := option{TimedBoostDurationSeconds}
            )
            if (DebugLog?):
                Print("[stat_modifier_stack] Timed boost ({TimedBoostMultiplier}x for {TimedBoostDurationSeconds}s) -> Total: {Total}x")

    OnEventBoostPressed(Agent : agent) : void =
        if (Player := player[Agent]):
            Total := RewardMultiplierStack.AddModifier(
                Player,
                "event_boost",
                EventBoostMultiplier,
                ?Duration := option{EventBoostDurationSeconds}
            )
            if (DebugLog?):
                Print("[stat_modifier_stack] Event boost ({EventBoostMultiplier}x for {EventBoostDurationSeconds}s) -> Total: {Total}x")
