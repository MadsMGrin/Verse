using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }
using { /Verse.org/Verse }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# INACTIVITY MONITOR (ROOT IDLE / AFK DETECTOR)
# ============================================================================
# Tracks each player's world position and view rotation delta against an
# anchored baseline over a configurable timeout. Fires `OnBecameIdle(Player)`
# once when a player goes AFK and `OnResumedActive(Player)` once when they
# move, look around, or are explicitly marked active via `MarkPlayerActive`.
# Supports optional zero-code Trigger and Teleporter hooks (with automatic
# post-teleport re-anchoring so teleporting an idle player never causes a
# false resume) and full disconnect cleanup.
#
# UEFN Setup:
#   1. Place `inactivity_monitor_device` in your island (no devices required).
#   2. Tune `IdleTimeoutSeconds` (default 60.0), `PositionThresholdCm` (15.0),
#      and `ViewRotationThresholdDegrees` (3.0) in the Details panel.
#   3. Optional zero-code wiring:
#      - Assign `OptionalOnBecameIdleTrigger` / `OptionalOnResumedActiveTrigger`
#        to drive HUD, audio, or class/team swaps when AFK state changes.
#      - Assign `OptionalIdleTeleporter` (e.g. an AFK lounge) and/or
#        `OptionalResumeTeleporter` (e.g. arena return pad).
#   4. Or subscribe from Verse:
#        @editable InactivityMonitor : inactivity_monitor_device = inactivity_monitor_device{}
#        InactivityMonitor.OnBecameIdle.Subscribe(HandlePlayerIdle)
#        InactivityMonitor.OnResumedActive.Subscribe(HandlePlayerActive)
# ============================================================================

inactivity_player_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:player) : void}

inactivity_player_signal_handle<internal> := class(cancelable):
    Owner<public> : inactivity_player_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

inactivity_player_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []inactivity_player_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:player) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := inactivity_player_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        inactivity_player_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : player) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []inactivity_player_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

inactivity_player_record<internal> := class:
    var HasBaseline<public> : logic = false
    var AnchorPosition<public> : vector3 = vector3{}
    var AnchorViewRotation<public> : rotation = rotation{}
    var IdleSeconds<public> : float = 0.0
    var IsIdle<public> : logic = false
    var LastSampleTime<public> : float = 0.0
    var SuppressActivityUntil<public> : float = 0.0

inactivity_monitor_device<public> := class(creative_device):

    # Seconds without exceeding movement or look thresholds before a player becomes idle.
    @editable
    IdleTimeoutSeconds : float = 60.0

    # Seconds between position/view samples (clamped to >= 0.1s).
    @editable
    PollIntervalSeconds : float = 0.5

    # Minimum distance (cm) from the anchored position that counts as player movement.
    @editable
    PositionThresholdCm : float = 15.0

    # Minimum view rotation angle (degrees) from the anchored view that counts as look activity.
    @editable
    ViewRotationThresholdDegrees : float = 3.0

    # Starts monitoring automatically on OnBegin when true.
    @editable
    EnabledAtStart : logic = true

    # When true, eliminated/respawning players do not accumulate idle time.
    @editable
    PauseIdleTimerWhileEliminated : logic = true

    # Optional zero-code output: triggered with the player when they become idle.
    @editable
    OptionalOnBecameIdleTrigger : ?trigger_device = false

    # Optional zero-code output: triggered with the player when they resume activity.
    @editable
    OptionalOnResumedActiveTrigger : ?trigger_device = false

    # Optional: teleports the player here when they become idle (e.g. AFK lounge).
    @editable
    OptionalIdleTeleporter : ?teleporter_device = false

    # Optional: teleports the player here when they resume activity.
    @editable
    OptionalResumeTeleporter : ?teleporter_device = false

    @editable
    DebugLog : logic = false

    OnBecameIdle<public> : inactivity_player_signal = inactivity_player_signal{}
    OnResumedActive<public> : inactivity_player_signal = inactivity_player_signal{}

    var ActiveTimeoutSeconds<private> : float = 60.0
    var MonitorEnabled<private> : logic = true
    var TrackedPlayers<private> : [player]inactivity_player_record = map{}
    var Subscriptions<private> : []cancelable = array{}
    var CancelPollEvent<private> : event() = event(){}

    OnBegin<override>()<suspends> : void =
        set ActiveTimeoutSeconds = Max(1.0, IdleTimeoutSeconds)
        set MonitorEnabled = EnabledAtStart

        Playspace := GetPlayspace()
        set Subscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(OnPlayerAdded),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

        for (ExistingPlayer : Playspace.GetPlayers()):
            RegisterPlayer(ExistingPlayer)

        spawn { PollLoop() }

    OnEnd<override>() : void =
        CancelPollEvent.Signal()
        set MonitorEnabled = false
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        set TrackedPlayers = map{}
        OnBecameIdle.Clear()
        OnResumedActive.Clear()

    # Enables inactivity monitoring and resets sample timestamps to avoid a large catch-up jump.
    Enable<public>() : void =
        if (not MonitorEnabled?):
            set MonitorEnabled = true
            Now := GetSimulationElapsedTime()
            for (Record : TrackedPlayers):
                set Record.LastSampleTime = Now
                set Record.HasBaseline = false

    # Disables inactivity monitoring. Optionally clears idle flags and fires OnResumedActive.
    Disable<public>(?ResetIdleStates : logic = false) : void =
        set MonitorEnabled = false
        if (ResetIdleStates?):
            IdleList := GetIdlePlayers()
            for (IdlePlayer : IdleList):
                if (Record := TrackedPlayers[IdlePlayer]):
                    set Record.IdleSeconds = 0.0
                    set Record.IsIdle = false
                    set Record.HasBaseline = false
                    OnResumedActive.Emit(IdlePlayer)

    IsEnabled<public>()<decides><transacts> : void =
        MonitorEnabled?

    # Updates the idle timeout at runtime (clamped to >= 1.0s).
    SetIdleTimeoutSeconds<public>(NewTimeoutSeconds : float) : void =
        set ActiveTimeoutSeconds = Max(1.0, NewTimeoutSeconds)

    IsPlayerIdle<public>(Player : player)<decides><transacts> : void =
        Record := TrackedPlayers[Player]
        Record.IsIdle?

    GetIdleSeconds<public>(Player : player)<transacts> : float =
        if (Record := TrackedPlayers[Player]):
            return Record.IdleSeconds
        return 0.0

    GetIdlePlayers<public>()<transacts> : []player =
        var Result : []player = array{}
        for (TrackedPlayer -> Record : TrackedPlayers):
            if (Record.IsIdle?):
                set Result += array{TrackedPlayer}
        return Result

    GetActivePlayers<public>()<transacts> : []player =
        var Result : []player = array{}
        for (TrackedPlayer -> Record : TrackedPlayers):
            if (not Record.IsIdle?):
                set Result += array{TrackedPlayer}
        return Result

    GetIdleCount<public>()<transacts> : int =
        var Count : int = 0
        for (Record : TrackedPlayers):
            if (Record.IsIdle?):
                set Count += 1
        return Count

    # Explicitly reports activity for a player (e.g. from UI clicks or Signal Remote presses).
    MarkPlayerActive<public>(Player : player) : void =
        if (Record := TrackedPlayers[Player]):
            Now := GetSimulationElapsedTime()
            set Record.IdleSeconds = 0.0
            set Record.LastSampleTime = Now
            if (
                Player.IsActive[]
                Char := Player.GetFortCharacter[]
                Char.IsActive[]
            ):
                set Record.AnchorPosition = Char.GetTransform().Translation
                set Record.AnchorViewRotation = Char.GetViewRotation()
                set Record.HasBaseline = true
            else:
                set Record.HasBaseline = false

            if (Record.IsIdle?):
                HandlePlayerResumedActive(Player, Record, Now)

    OnPlayerAdded<private>(JoiningPlayer : player) : void =
        RegisterPlayer(JoiningPlayer)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        var Remaining : [player]inactivity_player_record = map{}
        for (Key -> Val : TrackedPlayers, Key <> LeavingPlayer):
            if (set Remaining[Key] = Val) {}
        set TrackedPlayers = Remaining

        if (DebugLog?):
            Print("[inactivity_monitor] Cleaned up disconnected player (tracked: {TrackedPlayers.Length})")

    RegisterPlayer<private>(Player : player) : void =
        if (TrackedPlayers[Player]):
            return

        Now := GetSimulationElapsedTime()
        Record := inactivity_player_record{
            LastSampleTime := Now
        }
        if (
            Player.IsActive[]
            Char := Player.GetFortCharacter[]
            Char.IsActive[]
            Char.GetHealth() > 0.0
        ):
            set Record.AnchorPosition = Char.GetTransform().Translation
            set Record.AnchorViewRotation = Char.GetViewRotation()
            set Record.HasBaseline = true

        if (set TrackedPlayers[Player] = Record) {}

        if (DebugLog?):
            Print("[inactivity_monitor] Tracking player (tracked: {TrackedPlayers.Length})")

    PollLoop<private>()<suspends> : void =
        SafePoll := Max(0.1, PollIntervalSeconds)
        race:
            CancelPollEvent.Await()
            loop:
                Sleep(SafePoll)
                if (MonitorEnabled?):
                    EvaluatePlayers(SafePoll)

    EvaluatePlayers<private>(SafePoll : float) : void =
        Now := GetSimulationElapsedTime()
        SafeTimeout := Max(1.0, ActiveTimeoutSeconds)
        PosThresh := Max(0.1, PositionThresholdCm)
        PosThreshSq := PosThresh * PosThresh
        RotThreshRad := DegreesToRadians(Max(0.1, ViewRotationThresholdDegrees))

        PlayspacePlayers := GetPlayspace().GetPlayers()
        for (Player : PlayspacePlayers):
            if (not TrackedPlayers[Player]):
                RegisterPlayer(Player)

            if (Record := TrackedPlayers[Player]):
                Step := Max(0.0, Now - Record.LastSampleTime)
                set Record.LastSampleTime = Now

                if (
                    Player.IsActive[]
                    Char := Player.GetFortCharacter[]
                    Char.IsActive[]
                    Char.GetHealth() > 0.0
                ):
                    CurrentPos := Char.GetTransform().Translation
                    CurrentViewRot := Char.GetViewRotation()

                    # Re-anchor without counting movement during initial sample or post-teleport grace window.
                    if (not Record.HasBaseline? or Now < Record.SuppressActivityUntil):
                        set Record.AnchorPosition = CurrentPos
                        set Record.AnchorViewRotation = CurrentViewRot
                        set Record.HasBaseline = true
                    else:
                        MovedDistSq := ComputeDistanceSquared(Record.AnchorPosition, CurrentPos)
                        RotDeltaRad := AngularDistance(Record.AnchorViewRotation, CurrentViewRot)

                        if (MovedDistSq >= PosThreshSq or RotDeltaRad >= RotThreshRad):
                            set Record.AnchorPosition = CurrentPos
                            set Record.AnchorViewRotation = CurrentViewRot
                            set Record.IdleSeconds = 0.0

                            if (Record.IsIdle?):
                                HandlePlayerResumedActive(Player, Record, Now)
                        else:
                            set Record.IdleSeconds += Step
                            if (not Record.IsIdle?, Record.IdleSeconds >= SafeTimeout):
                                HandlePlayerBecameIdle(Player, Record, Now, SafePoll)
                else:
                    set Record.HasBaseline = false
                    if (not PauseIdleTimerWhileEliminated?):
                        set Record.IdleSeconds += Step
                        if (not Record.IsIdle?, Record.IdleSeconds >= SafeTimeout):
                            HandlePlayerBecameIdle(Player, Record, Now, SafePoll)

    HandlePlayerBecameIdle<private>(Player : player, Record : inactivity_player_record, Now : float, SafePoll : float) : void =
        if (Record.IsIdle?):
            return
        set Record.IsIdle = true

        if (IdleTrigger := OptionalOnBecameIdleTrigger?):
            IdleTrigger.Trigger(Player)

        if (IdleTeleporter := OptionalIdleTeleporter?):
            # Suppress movement checks briefly so the teleport displacement does not immediately trigger resume.
            set Record.SuppressActivityUntil = Now + Max(0.5, SafePoll * 2.0)
            set Record.HasBaseline = false
            IdleTeleporter.Teleport(Player)

        if (DebugLog?):
            Print("[inactivity_monitor] Player became idle (idle count: {GetIdleCount()})")

        OnBecameIdle.Emit(Player)

    HandlePlayerResumedActive<private>(Player : player, Record : inactivity_player_record, Now : float) : void =
        if (not Record.IsIdle?):
            return
        set Record.IsIdle = false
        set Record.IdleSeconds = 0.0

        if (ResumeTrigger := OptionalOnResumedActiveTrigger?):
            ResumeTrigger.Trigger(Player)

        if (ResumeTeleporter := OptionalResumeTeleporter?):
            set Record.SuppressActivityUntil = Now + 0.5
            set Record.HasBaseline = false
            ResumeTeleporter.Teleport(Player)

        if (DebugLog?):
            Print("[inactivity_monitor] Player resumed active (idle count: {GetIdleCount()})")

        OnResumedActive.Emit(Player)

    ComputeDistanceSquared<private>(A : vector3, B : vector3)<transacts> : float =
        DX := B.X - A.X
        DY := B.Y - A.Y
        DZ := B.Z - A.Z
        return DX * DX + DY * DY + DZ * DZ
