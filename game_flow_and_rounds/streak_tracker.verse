using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Fortnite.com/Game }
using { /Verse.org/Simulation }
using { /Verse.org/Verse }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PER-PLAYER STREAK / COMBO TRACKER
# ============================================================================
# Reusable per-player streak/combo counter for killstreaks, mining chains,
# win streaks, or timed combos. Supports optional auto-decay timeout (which
# cleanly cancels and restarts on every new increment), @editable milestone
# threshold triggers ({Count, TriggerDevice}) that fire once per threshold
# per streak, and clean reset on elimination or player leave.
#
# UEFN Setup:
#   1. Place `streak_tracker_device` in your island.
#   2. Optional: set `DecayTimeoutSeconds` (> 0.0 enables combo decay; 0.0 =
#      no decay) and add entries to `Milestones` (`Count` + `TriggerDevice`).
#   3. Drive streaks either with zero code (`IncrementOnElimination` for
#      killstreaks, or `OptionalIncrementTrigger` / `OptionalResetTrigger`)
#      or from Verse via `TrackerDevice.Increment(Player)` / `ResetStreak(Player)`.
#      You can also instantiate `streak_tracker{}` directly inside your own device.
# ============================================================================

streak_reset_reason<public> := enum:
    Manual
    Decay
    Elimination
    PlayerLeft

streak_milestone<public> := class<concrete>:
    @editable
    Count<public> : int = 3

    @editable
    TriggerDevice<public> : trigger_device = trigger_device{}

streak_changed_info<public> := struct:
    Player<public> : player
    PreviousStreak<public> : int
    CurrentStreak<public> : int
    BestStreak<public> : int

streak_milestone_info<public> := struct:
    Player<public> : player
    MilestoneCount<public> : int
    CurrentStreak<public> : int

streak_reset_info<public> := struct:
    Player<public> : player
    PreviousStreak<public> : int
    Reason<public> : streak_reset_reason

streak_changed_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:streak_changed_info) : void}

streak_changed_signal_handle<internal> := class(cancelable):
    Owner<public> : streak_changed_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

streak_changed_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []streak_changed_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:streak_changed_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := streak_changed_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        streak_changed_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : streak_changed_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []streak_changed_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

streak_milestone_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:streak_milestone_info) : void}

streak_milestone_signal_handle<internal> := class(cancelable):
    Owner<public> : streak_milestone_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

streak_milestone_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []streak_milestone_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:streak_milestone_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := streak_milestone_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        streak_milestone_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : streak_milestone_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []streak_milestone_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

streak_reset_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:streak_reset_info) : void}

streak_reset_signal_handle<internal> := class(cancelable):
    Owner<public> : streak_reset_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

streak_reset_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []streak_reset_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:streak_reset_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := streak_reset_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        streak_reset_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : streak_reset_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []streak_reset_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

streak_player_record<internal> := class:
    var CurrentStreak<public> : int = 0
    var BestStreak<public> : int = 0
    var DecayToken<public> : int = 0
    var DecayCancelEvent<public> : event() = event(){}
    var ExpiresAt<public> : ?float = false
    var FiredMilestoneIndices<public> : [int]logic = map{}
    var Removed<public> : logic = false

    CancelDecay<public>() : void =
        set DecayToken += 1
        set ExpiresAt = false
        OldCancel := DecayCancelEvent
        set DecayCancelEvent = event(){}
        OldCancel.Signal()

streak_tracker<public> := class:

    # Seconds before an inactive streak resets to 0 (<= 0.0 disables decay).
    DecayTimeoutSeconds<public> : float = 0.0

    # Optional threshold triggers fired once per threshold per streak.
    Milestones<public> : []streak_milestone = array{}

    StreakChangedEvent<public> : streak_changed_signal = streak_changed_signal{}
    MilestoneReachedEvent<public> : streak_milestone_signal = streak_milestone_signal{}
    StreakResetEvent<public> : streak_reset_signal = streak_reset_signal{}

    var RecordsByPlayer<private> : [player]streak_player_record = map{}

    # Increments Player's streak by Amount (default 1), cancels/restarts any
    # active decay timer, fires newly reached milestones once, and returns
    # the player's new streak count.
    Increment<public>(Player : player, ?Amount : int = 1) : int =
        if (Amount <= 0):
            return GetStreak(Player)

        Record := GetOrCreateRecord(Player)
        Previous := Record.CurrentStreak

        Record.CancelDecay()

        NewStreak := Previous + Amount
        set Record.CurrentStreak = NewStreak
        if (NewStreak > Record.BestStreak):
            set Record.BestStreak = NewStreak

        if (DecayTimeoutSeconds > 0.0):
            ExpectedToken := Record.DecayToken
            CancelEvent := Record.DecayCancelEvent
            set Record.ExpiresAt = option{GetSimulationElapsedTime() + DecayTimeoutSeconds}
            spawn { RunDecayTimer(Player, Record, ExpectedToken, CancelEvent, DecayTimeoutSeconds) }

        StreakChangedEvent.Emit(streak_changed_info{
            Player := Player
            PreviousStreak := Previous
            CurrentStreak := NewStreak
            BestStreak := Record.BestStreak
        })

        if (not Record.Removed?, Record.CurrentStreak > 0):
            EvaluateMilestones(Player, Record)
        return Record.CurrentStreak

    # Resets Player's current streak to 0, cancels any pending decay timer,
    # and clears milestone fire tracking so thresholds can fire again next streak.
    ResetStreak<public>(Player : player, ?Reason : streak_reset_reason = streak_reset_reason.Manual) : void =
        if (Record := RecordsByPlayer[Player]):
            Previous := Record.CurrentStreak
            Record.CancelDecay()
            set Record.CurrentStreak = 0
            set Record.FiredMilestoneIndices = map{}

            if (Previous > 0):
                StreakResetEvent.Emit(streak_reset_info{
                    Player := Player
                    PreviousStreak := Previous
                    Reason := Reason
                })
                StreakChangedEvent.Emit(streak_changed_info{
                    Player := Player
                    PreviousStreak := Previous
                    CurrentStreak := 0
                    BestStreak := Record.BestStreak
                })

    # Resets all currently tracked players' streaks.
    ResetAllStreaks<public>(?Reason : streak_reset_reason = streak_reset_reason.Manual) : void =
        var Players : []player = array{}
        for (TrackedPlayer -> Record : RecordsByPlayer):
            set Players += array{TrackedPlayer}
        for (TrackedPlayer : Players):
            ResetStreak(TrackedPlayer, ?Reason := Reason)

    GetStreak<public>(Player : player)<transacts> : int =
        if (Record := RecordsByPlayer[Player], not Record.Removed?):
            return Record.CurrentStreak
        return 0

    GetBestStreak<public>(Player : player)<transacts> : int =
        if (Record := RecordsByPlayer[Player], not Record.Removed?):
            return Record.BestStreak
        return 0

    # Returns remaining seconds before decay, or 0.0 if decay is disabled or inactive.
    GetRemainingDecaySeconds<public>(Player : player)<transacts> : float =
        if (
            Record := RecordsByPlayer[Player]
            not Record.Removed?
            Record.CurrentStreak > 0
            ExpiresAt := Record.ExpiresAt?
        ):
            Remaining := ExpiresAt - GetSimulationElapsedTime()
            if (Remaining > 0.0):
                return Remaining
        return 0.0

    HasActiveStreak<public>(Player : player)<decides><transacts> : void =
        Record := RecordsByPlayer[Player]
        not Record.Removed?
        Record.CurrentStreak > 0

    # Call from PlayerRemovedEvent to cancel timers and remove per-player state.
    RemovePlayer<public>(LeavingPlayer : player) : void =
        if (Record := RecordsByPlayer[LeavingPlayer]):
            Previous := Record.CurrentStreak
            set Record.Removed = true
            Record.CancelDecay()
            set Record.CurrentStreak = 0
            set Record.FiredMilestoneIndices = map{}

            var Remaining : [player]streak_player_record = map{}
            for (Key -> Val : RecordsByPlayer, Key <> LeavingPlayer):
                if (set Remaining[Key] = Val) {}
            set RecordsByPlayer = Remaining

            if (Previous > 0):
                StreakResetEvent.Emit(streak_reset_info{
                    Player := LeavingPlayer
                    PreviousStreak := Previous
                    Reason := streak_reset_reason.PlayerLeft
                })

    GetOrCreateRecord<private>(Player : player) : streak_player_record =
        if (Existing := RecordsByPlayer[Player]):
            return Existing
        Created := streak_player_record{}
        if (set RecordsByPlayer[Player] = Created) {}
        return Created

    EvaluateMilestones<private>(Player : player, Record : streak_player_record) : void =
        for (Index -> Milestone : Milestones):
            if (not Record.Removed?, Milestone.Count > 0, Record.CurrentStreak >= Milestone.Count):
                if (not Record.FiredMilestoneIndices[Index]):
                    if (set Record.FiredMilestoneIndices[Index] = true) {}
                    Milestone.TriggerDevice.Trigger(Player)
                    MilestoneReachedEvent.Emit(streak_milestone_info{
                        Player := Player
                        MilestoneCount := Milestone.Count
                        CurrentStreak := Record.CurrentStreak
                    })

    RunDecayTimer<private>(
        Player : player,
        Record : streak_player_record,
        ExpectedToken : int,
        CancelEvent : event(),
        DurationSeconds : float
    )<suspends> : void =
        var TimedOut : logic = false
        race:
            CancelEvent.Await()
            block:
                Sleep(DurationSeconds)
                set TimedOut = true

        if (
            TimedOut?
            not Record.Removed?
            Record.DecayToken = ExpectedToken
            Record.CurrentStreak > 0
        ):
            ResetStreak(Player, ?Reason := streak_reset_reason.Decay)

streak_elim_binding<internal> := class:
    LeaveEvent<public> : event() = event(){}
    var HasLeft<public> : logic = false
    var ElimSub<public> : ?cancelable = false
    var WatchingRespawn<public> : logic = false

    CancelElimSub<public>()<transacts> : void =
        if (Handle := ElimSub?):
            Handle.Cancel()
            set ElimSub = false

streak_tracker_device<public> := class(creative_device):

    # Seconds before an inactive streak decays to 0 (0.0 disables decay).
    @editable
    DecayTimeoutSeconds : float = 0.0

    # Milestone thresholds that fire once per streak when reached.
    @editable
    Milestones : []streak_milestone = array{}

    # Automatically resets a player's streak when they are eliminated.
    @editable
    ResetOnElimination : logic = true

    # Optional killstreak mode: automatically increments the eliminator's streak.
    @editable
    IncrementOnElimination : logic = false

    # Optional zero-code input: triggering increments the instigating player's streak.
    @editable
    OptionalIncrementTrigger : ?trigger_device = false

    # Optional zero-code input: triggering resets the instigating player's streak.
    @editable
    OptionalResetTrigger : ?trigger_device = false

    @editable
    DebugLog : logic = false

    var Tracker<private> : streak_tracker = streak_tracker{}
    var ElimBindings<private> : [player]streak_elim_binding = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Tracker = streak_tracker{
            DecayTimeoutSeconds := DecayTimeoutSeconds
            Milestones := Milestones
        }

        if (DebugLog?):
            set Subscriptions += array{
                Tracker.StreakChangedEvent.Subscribe(OnDebugStreakChanged),
                Tracker.MilestoneReachedEvent.Subscribe(OnDebugMilestoneReached),
                Tracker.StreakResetEvent.Subscribe(OnDebugStreakReset)
            }

        if (IncTrig := OptionalIncrementTrigger?):
            set Subscriptions += array{IncTrig.TriggeredEvent.Subscribe(OnIncrementTrigger)}
        if (ResetTrig := OptionalResetTrigger?):
            set Subscriptions += array{ResetTrig.TriggeredEvent.Subscribe(OnResetTrigger)}

        Playspace := GetPlayspace()
        set Subscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(OnPlayerAdded),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

        if (ResetOnElimination? or IncrementOnElimination?):
            for (ExistingPlayer : Playspace.GetPlayers()):
                RegisterPlayerElimination(ExistingPlayer)

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        for (Player -> Binding : ElimBindings):
            set Binding.HasLeft = true
            Binding.CancelElimSub()
            Binding.LeaveEvent.Signal()
            Tracker.RemovePlayer(Player)
        set ElimBindings = map{}
        Tracker.StreakChangedEvent.Clear()
        Tracker.MilestoneReachedEvent.Clear()
        Tracker.StreakResetEvent.Clear()

    GetTracker<public>()<transacts> : streak_tracker =
        Tracker

    Increment<public>(Player : player, ?Amount : int = 1) : int =
        Tracker.Increment(Player, ?Amount := Amount)

    IncrementAgent<public>(Agent : agent, ?Amount : int = 1) : int =
        if (Player := player[Agent]):
            return Tracker.Increment(Player, ?Amount := Amount)
        return 0

    ResetStreak<public>(Player : player, ?Reason : streak_reset_reason = streak_reset_reason.Manual) : void =
        Tracker.ResetStreak(Player, ?Reason := Reason)

    ResetAgentStreak<public>(Agent : agent, ?Reason : streak_reset_reason = streak_reset_reason.Manual) : void =
        if (Player := player[Agent]):
            Tracker.ResetStreak(Player, ?Reason := Reason)

    ResetAllStreaks<public>(?Reason : streak_reset_reason = streak_reset_reason.Manual) : void =
        Tracker.ResetAllStreaks(?Reason := Reason)

    GetStreak<public>(Player : player)<transacts> : int =
        Tracker.GetStreak(Player)

    GetBestStreak<public>(Player : player)<transacts> : int =
        Tracker.GetBestStreak(Player)

    GetRemainingDecaySeconds<public>(Player : player)<transacts> : float =
        Tracker.GetRemainingDecaySeconds(Player)

    HasActiveStreak<public>(Player : player)<decides><transacts> : void =
        Tracker.HasActiveStreak[Player]

    OnIncrementTrigger<private>(MaybeAgent : ?agent) : void =
        if (Agent := MaybeAgent?, Player := player[Agent]):
            Tracker.Increment(Player)

    OnResetTrigger<private>(MaybeAgent : ?agent) : void =
        if (Agent := MaybeAgent?, Player := player[Agent]):
            Tracker.ResetStreak(Player, ?Reason := streak_reset_reason.Manual)

    OnPlayerAdded<private>(JoiningPlayer : player) : void =
        if (ResetOnElimination? or IncrementOnElimination?):
            RegisterPlayerElimination(JoiningPlayer)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        if (Binding := ElimBindings[LeavingPlayer]):
            set Binding.HasLeft = true
            Binding.CancelElimSub()

            var Remaining : [player]streak_elim_binding = map{}
            for (Key -> Val : ElimBindings, Key <> LeavingPlayer):
                if (set Remaining[Key] = Val) {}
            set ElimBindings = Remaining

            Binding.LeaveEvent.Signal()

        Tracker.RemovePlayer(LeavingPlayer)

    RegisterPlayerElimination<private>(Player : player) : void =
        if (ElimBindings[Player]):
            return

        Binding := streak_elim_binding{}
        if (set ElimBindings[Player] = Binding) {}

        Bound := BindCharacterElimination(Player, Binding)
        if (not Bound?):
            spawn { WaitForCharacterAndBind(Player, Binding) }

    BindCharacterElimination<private>(Player : player, Binding : streak_elim_binding) : logic =
        if (Binding.HasLeft?):
            return false
        Binding.CancelElimSub()
        if (Char := Player.GetFortCharacter[]):
            Handle := Char.EliminatedEvent().Subscribe(OnCharacterEliminated)
            set Binding.ElimSub = option{Handle}
            return true
        return false

    WaitForCharacterAndBind<private>(Player : player, Binding : streak_elim_binding)<suspends> : void =
        race:
            Binding.LeaveEvent.Await()
            loop:
                if (Binding.HasLeft?):
                    break
                Bound := BindCharacterElimination(Player, Binding)
                if (Bound?):
                    break
                Sleep(0.2)

    OnCharacterEliminated<private>(Result : elimination_result) : void =
        if (
            VictimAgent := Result.EliminatedCharacter.GetAgent[]
            VictimPlayer := player[VictimAgent]
        ):
            if (ResetOnElimination?):
                Tracker.ResetStreak(VictimPlayer, ?Reason := streak_reset_reason.Elimination)

            if (IncrementOnElimination?):
                if (
                    KillerChar := Result.EliminatingCharacter?
                    KillerAgent := KillerChar.GetAgent[]
                    KillerPlayer := player[KillerAgent]
                    KillerPlayer <> VictimPlayer
                ):
                    Tracker.Increment(KillerPlayer)

            if (Binding := ElimBindings[VictimPlayer], not Binding.HasLeft?, not Binding.WatchingRespawn?):
                set Binding.WatchingRespawn = true
                spawn { WatchForRespawnAndRebind(VictimPlayer, Binding) }

    WatchForRespawnAndRebind<private>(Player : player, Binding : streak_elim_binding)<suspends> : void =
        race:
            Binding.LeaveEvent.Await()
            block:
                Sleep(0.2)
                loop:
                    if (Binding.HasLeft?):
                        break
                    if (
                        Player.IsActive[]
                        Char := Player.GetFortCharacter[]
                        Char.IsActive[]
                        Char.GetHealth() > 0.0
                    ):
                        BindCharacterElimination(Player, Binding)
                        break
                    Sleep(0.2)
        set Binding.WatchingRespawn = false

    OnDebugStreakChanged<private>(Info : streak_changed_info) : void =
        Print("[streak_tracker] Streak: {Info.PreviousStreak} -> {Info.CurrentStreak} (best: {Info.BestStreak})")

    OnDebugMilestoneReached<private>(Info : streak_milestone_info) : void =
        Print("[streak_tracker] Milestone reached: {Info.MilestoneCount} (current: {Info.CurrentStreak})")

    OnDebugStreakReset<private>(Info : streak_reset_info) : void =
        ReasonText := case (Info.Reason):
            streak_reset_reason.Manual => "Manual"
            streak_reset_reason.Decay => "Decay"
            streak_reset_reason.Elimination => "Elimination"
            streak_reset_reason.PlayerLeft => "PlayerLeft"
        Print("[streak_tracker] Streak reset from {Info.PreviousStreak} ({ReasonText})")
