using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /Verse.org/Verse }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# COUNTDOWN / SCHEDULE CLOCK
# ============================================================================
# Reusable Verse countdown and schedule clock with Start, Pause, Resume,
# Reset, Cancel, AddTime, a formatted MM:SS string helper, configurable
# threshold callbacks (e.g. 10s warning), TickEvent, and CompletedEvent.
#
# Key features:
#   - Zero orphaned loops: every Start/Pause/Resume/Reset/Cancel increments a
#     generation token and signals a cancel event so previous loops exit at once.
#   - Drift-free timing: remaining time is anchored to GetSimulationElapsedTime()
#     rather than accumulated Sleep() deltas.
#   - Precise threshold wakeups: sleeps directly to the next threshold, tick,
#     or completion so warning callbacks fire on time even if TickInterval is 0.
#   - Reusable in pure Verse (`countdown_clock{}`) or zero-code via
#     `countdown_clock_device` with @editable Trigger Devices.
#
# UEFN Setup:
#   1. Pure Verse: instantiate `countdown_clock{DurationSeconds := 60.0}` in
#      your device, register warnings with `Clock.AddThreshold(10.0, OnWarn)`,
#      subscribe to `Clock.CompletedEvent.Subscribe(OnDone)` (or `Await()`),
#      and call `Clock.Start()`, `Clock.Pause()`, `Clock.Resume()`, `Clock.Reset()`.
#   2. Zero-code Device: place `countdown_clock_device` in your island, set
#      `DurationSeconds`, add entries to `Thresholds` (e.g. 10.0s + Trigger),
#      and bind optional Start/Pause/Resume/Reset/Cancel/Completed Triggers.
# ============================================================================

# Formats a whole number of seconds into "MM:SS" (clamped >= 0).
FormatCountdownSecondsMMSS<public>(TotalSeconds : int)<transacts> : string =
    Clamped := if (TotalSeconds < 0) then 0 else TotalSeconds
    Minutes := Quotient[Clamped, 60] or 0
    Seconds := Mod[Clamped, 60] or 0
    MinText := if (Minutes < 10) then "0{Minutes}" else "{Minutes}"
    SecText := if (Seconds < 10) then "0{Seconds}" else "{Seconds}"
    "{MinText}:{SecText}"

# Formats remaining float seconds into "MM:SS" using ceiling rounding
# (e.g. 65.0 -> "01:05", 0.2 -> "00:01", 0.0 -> "00:00").
FormatCountdownMMSS<public>(RemainingSeconds : float)<transacts> : string =
    if (RemainingSeconds <= 0.0):
        return "00:00"
    WholeSeconds := Ceil[RemainingSeconds] or 0
    FormatCountdownSecondsMMSS(WholeSeconds)

countdown_clock_state<public> := enum:
    Idle
    Running
    Paused
    Completed

countdown_tick_info<public> := struct:
    RemainingSeconds<public> : float
    DurationSeconds<public> : float
    FormattedMMSS<public> : string
    State<public> : countdown_clock_state

countdown_threshold_info<public> := struct:
    ThresholdSeconds<public> : float
    RemainingSeconds<public> : float
    Label<public> : string

countdown_threshold_trigger<public> := class<concrete>:
    @editable
    AtRemainingSeconds<public> : float = 10.0

    @editable
    Label<public> : string = "Warning"

    @editable
    TriggerDevice<public> : trigger_device = trigger_device{}

countdown_tick_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:countdown_tick_info) : void}

countdown_tick_signal_handle<internal> := class(cancelable):
    Owner<public> : countdown_tick_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

countdown_tick_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []countdown_tick_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:countdown_tick_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := countdown_tick_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        countdown_tick_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : countdown_tick_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []countdown_tick_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

countdown_threshold_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:countdown_threshold_info) : void}

countdown_threshold_signal_handle<internal> := class(cancelable):
    Owner<public> : countdown_threshold_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

countdown_threshold_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []countdown_threshold_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:countdown_threshold_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := countdown_threshold_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        countdown_threshold_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : countdown_threshold_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []countdown_threshold_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

countdown_completed_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_() : void}

countdown_completed_signal_handle<internal> := class(cancelable):
    Owner<public> : countdown_completed_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

countdown_completed_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []countdown_completed_signal_entry = array{}
    var WaitEvent<private> : event() = event(){}

    Subscribe<public>(Callback : type {_() : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := countdown_completed_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        countdown_completed_signal_handle{Owner := Self, TokenId := Token}

    Await<public>()<suspends> : void =
        WaitEvent.Await()

    Emit<internal>() : void =
        CurrentWait := WaitEvent
        set WaitEvent = event(){}
        CurrentWait.Signal()

        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback()

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []countdown_completed_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

countdown_threshold_entry<internal> := class:
    Id<public> : int
    AtRemainingSeconds<public> : float
    Label<public> : string
    Callback<public> : type {_(:float) : void}
    var Fired<public> : logic = false

countdown_threshold_handle<internal> := class(cancelable):
    Owner<public> : countdown_clock
    EntryId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveThreshold(EntryId)

countdown_clock<public> := class:

    # Default duration used by Start() / Reset() when no override is passed.
    DurationSeconds<public> : float = 60.0

    # Periodic TickEvent interval in seconds (<= 0.0 disables periodic ticks
    # while still firing thresholds and CompletedEvent precisely on time).
    TickIntervalSeconds<public> : float = 1.0

    TickEvent<public> : countdown_tick_signal = countdown_tick_signal{}
    ThresholdReachedEvent<public> : countdown_threshold_signal = countdown_threshold_signal{}
    CompletedEvent<public> : countdown_completed_signal = countdown_completed_signal{}

    var State<private> : countdown_clock_state = countdown_clock_state.Idle
    var HasInitialized<private> : logic = false
    var CurrentDuration<private> : float = 60.0
    var RemainingAtAnchor<private> : float = 60.0
    var StartedAtSimTime<private> : float = 0.0
    var RunToken<private> : int = 0
    var CancelLoopEvent<private> : event() = event(){}

    var NextThresholdId<private> : int = 1
    var Thresholds<private> : []countdown_threshold_entry = array{}

    # Registers a callback invoked once per run when remaining time reaches
    # `AtRemainingSeconds`. Returns a cancelable handle to unregister it.
    AddThreshold<public>(
        AtRemainingSeconds : float,
        Callback : type {_(:float) : void},
        ?Label : string = ""
    )<transacts> : cancelable =
        Id := NextThresholdId
        set NextThresholdId += 1
        ClampedAt := Max(0.0, AtRemainingSeconds)
        Entry := countdown_threshold_entry{
            Id := Id
            AtRemainingSeconds := ClampedAt
            Label := Label
            Callback := Callback
        }
        set Thresholds += array{Entry}
        countdown_threshold_handle{Owner := Self, EntryId := Id}

    ClearThresholds<public>()<transacts> : void =
        set Thresholds = array{}

    RemoveThreshold<internal>(EntryId : int)<transacts> : void =
        var Remaining : []countdown_threshold_entry = array{}
        for (Entry : Thresholds):
            if (Entry.Id <> EntryId):
                set Remaining += array{Entry}
        set Thresholds = Remaining

    # Starts a fresh countdown. Safely cancels any currently running loop first.
    Start<public>(?Duration : ?float = false) : void =
        StopActiveLoop()

        var TargetDuration : float = Max(0.0, DurationSeconds)
        if (OverrideDuration := Duration?):
            set TargetDuration = Max(0.0, OverrideDuration)

        set HasInitialized = true
        set CurrentDuration = TargetDuration
        ResetThresholdFlags()
        Token := RunToken

        if (TargetDuration <= 0.0):
            set RemainingAtAnchor = 0.0
            set State = countdown_clock_state.Completed
            EvaluateThresholds(0.0, Token)
            if (RunToken = Token):
                EmitTick()
            if (RunToken = Token):
                CompletedEvent.Emit()
            return

        set RemainingAtAnchor = TargetDuration
        set StartedAtSimTime = GetSimulationElapsedTime()
        set State = countdown_clock_state.Running

        EmitTick()
        if (RunToken <> Token or State <> countdown_clock_state.Running):
            return

        EvaluateThresholds(TargetDuration, Token)
        if (RunToken <> Token or State <> countdown_clock_state.Running):
            return

        LoopCancel := CancelLoopEvent
        spawn { RunLoop(Token, LoopCancel) }

    # Pauses a running countdown and cancels its active loop immediately.
    Pause<public>() : void =
        if (State <> countdown_clock_state.Running):
            return

        Remaining := GetRemainingSeconds()
        StopActiveLoop()
        set RemainingAtAnchor = Remaining
        set State = countdown_clock_state.Paused
        EmitTick()

    # Resumes a paused countdown without resetting threshold flags.
    Resume<public>() : void =
        if (State <> countdown_clock_state.Paused):
            return

        if (RemainingAtAnchor <= 0.0005):
            StopActiveLoop()
            CompleteNow(RunToken)
            return

        StopActiveLoop()
        set StartedAtSimTime = GetSimulationElapsedTime()
        set State = countdown_clock_state.Running

        Token := RunToken
        EmitTick()
        if (RunToken <> Token or State <> countdown_clock_state.Running):
            return

        LoopCancel := CancelLoopEvent
        spawn { RunLoop(Token, LoopCancel) }

    TogglePause<public>() : void =
        case (State):
            countdown_clock_state.Running =>
                Pause()
            countdown_clock_state.Paused =>
                Resume()
            _ => {}

    # Cancels any active loop, restores the full duration, and clears threshold
    # fire flags. Pass `?AutoStart := true` to immediately restart.
    Reset<public>(?Duration : ?float = false, ?AutoStart : logic = false) : void =
        StopActiveLoop()

        var TargetDuration : float = Max(0.0, DurationSeconds)
        if (OverrideDuration := Duration?):
            set TargetDuration = Max(0.0, OverrideDuration)

        set HasInitialized = true
        set CurrentDuration = TargetDuration
        set RemainingAtAnchor = TargetDuration
        set State = countdown_clock_state.Idle
        ResetThresholdFlags()

        if (AutoStart?):
            Start(?Duration := option{TargetDuration})
        else:
            EmitTick()

    # Cancels any active loop and sets state to Idle without firing CompletedEvent.
    Cancel<public>() : void =
        StopActiveLoop()
        set HasInitialized = true
        set RemainingAtAnchor = 0.0
        set State = countdown_clock_state.Idle
        EmitTick()

    # Adjusts remaining time by DeltaSeconds (positive adds time, negative subtracts).
    # If running, restarts the loop cleanly so wakeups match the updated time.
    AddTime<public>(DeltaSeconds : float) : void =
        if (not HasInitialized?):
            set HasInitialized = true
            set CurrentDuration = Max(0.0, DurationSeconds)
            set RemainingAtAnchor = CurrentDuration

        if (State = countdown_clock_state.Running):
            NewRemaining := Max(0.0, GetRemainingSeconds() + DeltaSeconds)
            StopActiveLoop()
            if (NewRemaining > CurrentDuration):
                set CurrentDuration = NewRemaining
            ReArmThresholdsAbove(NewRemaining)

            if (NewRemaining <= 0.0005):
                CompleteNow(RunToken)
                return

            set RemainingAtAnchor = NewRemaining
            set StartedAtSimTime = GetSimulationElapsedTime()
            Token := RunToken
            EmitTick()
            if (RunToken <> Token or State <> countdown_clock_state.Running):
                return
            EvaluateThresholds(NewRemaining, Token)
            if (RunToken <> Token or State <> countdown_clock_state.Running):
                return
            LoopCancel := CancelLoopEvent
            spawn { RunLoop(Token, LoopCancel) }
        else if (State = countdown_clock_state.Paused or State = countdown_clock_state.Idle):
            NewRemaining := Max(0.0, RemainingAtAnchor + DeltaSeconds)
            set RemainingAtAnchor = NewRemaining
            if (NewRemaining > CurrentDuration):
                set CurrentDuration = NewRemaining
            ReArmThresholdsAbove(NewRemaining)
            EmitTick()

    GetRemainingSeconds<public>()<transacts> : float =
        if (not HasInitialized?):
            return Max(0.0, DurationSeconds)
        if (State = countdown_clock_state.Running):
            Elapsed := GetSimulationElapsedTime() - StartedAtSimTime
            Remaining := RemainingAtAnchor - Elapsed
            if (Remaining > 0.0):
                return Remaining
            return 0.0
        Max(0.0, RemainingAtAnchor)

    GetDurationSeconds<public>()<transacts> : float =
        if (HasInitialized?):
            return CurrentDuration
        Max(0.0, DurationSeconds)

    GetFormattedTime<public>()<transacts> : string =
        FormatCountdownMMSS(GetRemainingSeconds())

    GetState<public>()<transacts> : countdown_clock_state =
        State

    IsRunning<public>()<decides><transacts> : void =
        State = countdown_clock_state.Running

    IsPaused<public>()<decides><transacts> : void =
        State = countdown_clock_state.Paused

    IsCompleted<public>()<decides><transacts> : void =
        State = countdown_clock_state.Completed

    StopActiveLoop<private>() : void =
        set RunToken += 1
        OldCancel := CancelLoopEvent
        set CancelLoopEvent = event(){}
        OldCancel.Signal()

    ResetThresholdFlags<private>()<transacts> : void =
        for (Entry : Thresholds):
            set Entry.Fired = false

    ReArmThresholdsAbove<private>(NewRemaining : float)<transacts> : void =
        for (Entry : Thresholds):
            if (Entry.AtRemainingSeconds < NewRemaining - 0.001):
                set Entry.Fired = false

    EmitTick<private>() : void =
        Remaining := GetRemainingSeconds()
        TickEvent.Emit(countdown_tick_info{
            RemainingSeconds := Remaining
            DurationSeconds := GetDurationSeconds()
            FormattedMMSS := FormatCountdownMMSS(Remaining)
            State := State
        })

    EvaluateThresholds<private>(Remaining : float, ExpectedToken : int) : void =
        Snapshot := Thresholds
        for (Entry : Snapshot):
            if (RunToken <> ExpectedToken):
                return
            if (not Entry.Fired?, Remaining <= Entry.AtRemainingSeconds + 0.001):
                set Entry.Fired = true
                Entry.Callback(Remaining)
                if (RunToken <> ExpectedToken):
                    return
                ThresholdReachedEvent.Emit(countdown_threshold_info{
                    ThresholdSeconds := Entry.AtRemainingSeconds
                    RemainingSeconds := Remaining
                    Label := Entry.Label
                })

    CompleteNow<private>(ExpectedToken : int) : void =
        if (RunToken <> ExpectedToken):
            return
        set RemainingAtAnchor = 0.0
        set State = countdown_clock_state.Completed
        EvaluateThresholds(0.0, ExpectedToken)
        if (RunToken <> ExpectedToken):
            return
        EmitTick()
        if (RunToken <> ExpectedToken):
            return
        CompletedEvent.Emit()

    RunLoop<private>(ExpectedToken : int, LoopCancelEvent : event())<suspends> : void =
        var NextTickAt : float = 0.0
        if (TickIntervalSeconds > 0.0):
            set NextTickAt = GetSimulationElapsedTime() + TickIntervalSeconds

        loop:
            if (RunToken <> ExpectedToken or State <> countdown_clock_state.Running):
                break

            Remaining := GetRemainingSeconds()
            if (Remaining <= 0.0005):
                CompleteNow(ExpectedToken)
                break

            EvaluateThresholds(Remaining, ExpectedToken)
            if (RunToken <> ExpectedToken or State <> countdown_clock_state.Running):
                break

            CurrentRemaining := GetRemainingSeconds()
            if (CurrentRemaining <= 0.0005):
                CompleteNow(ExpectedToken)
                break

            if (TickIntervalSeconds > 0.0):
                Now := GetSimulationElapsedTime()
                if (Now >= NextTickAt - 0.0005):
                    EmitTick()
                    if (RunToken <> ExpectedToken or State <> countdown_clock_state.Running):
                        break
                    set NextTickAt += TickIntervalSeconds
                    if (NextTickAt <= Now):
                        set NextTickAt = Now + TickIntervalSeconds

            var SleepSeconds : float = CurrentRemaining

            for (Entry : Thresholds):
                if (not Entry.Fired?, Entry.AtRemainingSeconds > 0.0, Entry.AtRemainingSeconds < CurrentRemaining - 0.001):
                    TimeToThreshold := CurrentRemaining - Entry.AtRemainingSeconds
                    if (TimeToThreshold < SleepSeconds):
                        set SleepSeconds = TimeToThreshold

            if (TickIntervalSeconds > 0.0):
                TimeToTick := NextTickAt - GetSimulationElapsedTime()
                if (TimeToTick > 0.0, TimeToTick < SleepSeconds):
                    set SleepSeconds = TimeToTick

            if (SleepSeconds < 0.001):
                set SleepSeconds = 0.001

            var Cancelled : logic = false
            race:
                block:
                    LoopCancelEvent.Await()
                    set Cancelled = true
                Sleep(SleepSeconds)

            if (Cancelled? or RunToken <> ExpectedToken or State <> countdown_clock_state.Running):
                break

countdown_threshold_trigger_adapter<internal> := class:
    TriggerDevice<public> : trigger_device

    OnReached<public>(RemainingSeconds : float) : void =
        TriggerDevice.Trigger()

countdown_clock_device<public> := class(creative_device):

    @editable
    DurationSeconds : float = 60.0

    @editable
    TickIntervalSeconds : float = 1.0

    @editable
    AutoStartOnBegin : logic = false

    # Optional warning/schedule triggers fired once per run at each threshold.
    @editable
    Thresholds : []countdown_threshold_trigger = array{}

    @editable
    OptionalStartTrigger : ?trigger_device = false

    @editable
    OptionalPauseTrigger : ?trigger_device = false

    @editable
    OptionalResumeTrigger : ?trigger_device = false

    @editable
    OptionalResetTrigger : ?trigger_device = false

    @editable
    OptionalCancelTrigger : ?trigger_device = false

    @editable
    OptionalCompletedTrigger : ?trigger_device = false

    @editable
    DebugLog : logic = false

    var Clock<private> : countdown_clock = countdown_clock{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Clock = countdown_clock{
            DurationSeconds := DurationSeconds
            TickIntervalSeconds := TickIntervalSeconds
        }

        for (Threshold : Thresholds):
            Adapter := countdown_threshold_trigger_adapter{TriggerDevice := Threshold.TriggerDevice}
            set Subscriptions += array{Clock.AddThreshold(Threshold.AtRemainingSeconds, Adapter.OnReached, ?Label := Threshold.Label)}

        set Subscriptions += array{Clock.CompletedEvent.Subscribe(OnClockCompleted)}

        if (DebugLog?):
            set Subscriptions += array{
                Clock.TickEvent.Subscribe(OnDebugTick),
                Clock.ThresholdReachedEvent.Subscribe(OnDebugThreshold)
            }

        if (StartTrig := OptionalStartTrigger?):
            set Subscriptions += array{StartTrig.TriggeredEvent.Subscribe(OnStartTrigger)}
        if (PauseTrig := OptionalPauseTrigger?):
            set Subscriptions += array{PauseTrig.TriggeredEvent.Subscribe(OnPauseTrigger)}
        if (ResumeTrig := OptionalResumeTrigger?):
            set Subscriptions += array{ResumeTrig.TriggeredEvent.Subscribe(OnResumeTrigger)}
        if (ResetTrig := OptionalResetTrigger?):
            set Subscriptions += array{ResetTrig.TriggeredEvent.Subscribe(OnResetTrigger)}
        if (CancelTrig := OptionalCancelTrigger?):
            set Subscriptions += array{CancelTrig.TriggeredEvent.Subscribe(OnCancelTrigger)}

        if (AutoStartOnBegin?):
            Clock.Start()

    OnEnd<override>() : void =
        Clock.Cancel()
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        Clock.ClearThresholds()
        Clock.TickEvent.Clear()
        Clock.ThresholdReachedEvent.Clear()
        Clock.CompletedEvent.Clear()

    GetClock<public>()<transacts> : countdown_clock =
        Clock

    Start<public>(?Duration : ?float = false) : void =
        Clock.Start(?Duration := Duration)

    Pause<public>() : void =
        Clock.Pause()

    Resume<public>() : void =
        Clock.Resume()

    TogglePause<public>() : void =
        Clock.TogglePause()

    Reset<public>(?Duration : ?float = false, ?AutoStart : logic = false) : void =
        Clock.Reset(?Duration := Duration, ?AutoStart := AutoStart)

    Cancel<public>() : void =
        Clock.Cancel()

    AddTime<public>(DeltaSeconds : float) : void =
        Clock.AddTime(DeltaSeconds)

    GetRemainingSeconds<public>()<transacts> : float =
        Clock.GetRemainingSeconds()

    GetFormattedTime<public>()<transacts> : string =
        Clock.GetFormattedTime()

    GetState<public>()<transacts> : countdown_clock_state =
        Clock.GetState()

    IsRunning<public>()<decides><transacts> : void =
        Clock.IsRunning[]

    IsPaused<public>()<decides><transacts> : void =
        Clock.IsPaused[]

    OnStartTrigger<private>(MaybeAgent : ?agent) : void =
        Clock.Start()

    OnPauseTrigger<private>(MaybeAgent : ?agent) : void =
        Clock.Pause()

    OnResumeTrigger<private>(MaybeAgent : ?agent) : void =
        Clock.Resume()

    OnResetTrigger<private>(MaybeAgent : ?agent) : void =
        Clock.Reset()

    OnCancelTrigger<private>(MaybeAgent : ?agent) : void =
        Clock.Cancel()

    OnClockCompleted<private>() : void =
        if (CompletedTrig := OptionalCompletedTrigger?):
            CompletedTrig.Trigger()
        if (DebugLog?):
            Print("[countdown_clock] Completed (00:00)")

    OnDebugTick<private>(Info : countdown_tick_info) : void =
        Print("[countdown_clock] {Info.FormattedMMSS}")

    OnDebugThreshold<private>(Info : countdown_threshold_info) : void =
        Print("[countdown_clock] Threshold '{Info.Label}' reached at {FormatCountdownMMSS(Info.RemainingSeconds)}")
