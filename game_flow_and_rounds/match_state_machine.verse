using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# MATCH / ROUND STATE MACHINE
# ============================================================================
# Clean 4-phase game loop: WaitingForPlayers -> Warmup -> Playing -> PostRound.
# Counts only active session players (alive or respawning), aborts an active
# round automatically if player count drops below `MinPlayersToStart` (when
# `AbortIfUnderMinPlayers` is on), and exposes `StateChangedEvent` +
# `EndRoundEarly()` for other scripts.
#
# UEFN Setup:
#   1. Place this device in your island and tune phase durations.
#   2. Optional: assign `ArenaTeleporter` and `LobbyTeleporter`.
#   3. From other devices, call `StateChangedEvent.Await()` or `EndRoundEarly()`.
# ============================================================================

match_state<public> := enum:
    WaitingForPlayers
    Warmup
    Playing
    PostRound

MatchStateToString<public>(State : match_state)<computes> : string =
    case (State):
        match_state.WaitingForPlayers => "Waiting For Players"
        match_state.Warmup => "Warmup"
        match_state.Playing => "Playing"
        match_state.PostRound => "Post-Round"

match_state_machine<public> := class(creative_device):

    @editable
    MinPlayersToStart : int = 1

    @editable
    WarmupSeconds : float = 10.0

    @editable
    RoundDurationSeconds : float = 120.0

    @editable
    PostRoundSeconds : float = 8.0

    @editable
    AbortIfUnderMinPlayers : logic = true

    @editable
    ArenaTeleporter : ?teleporter_device = false

    @editable
    LobbyTeleporter : ?teleporter_device = false

    @editable
    DebugLog : logic = false

    var CurrentState<public> : match_state = match_state.WaitingForPlayers
    var RoundNumber<public> : int = 0
    StateChangedEvent<public> : event(match_state) = event(match_state){}
    RoundEndedEarlyEvent<private> : event() = event(){}
    CancelLoopEvent<private> : event() = event(){}

    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }
        spawn { RunMatchLoop() }

    OnEnd<override>() : void =
        CancelLoopEvent.Signal()
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        if (AbortIfUnderMinPlayers?, CurrentState = match_state.Playing):
            if (CountActivePlayers(?Exclude := option{LeavingPlayer}) < Max(1, MinPlayersToStart)):
                EndRoundEarly()

    EndRoundEarly<public>() : void =
        if (CurrentState = match_state.Playing):
            RoundEndedEarlyEvent.Signal()

    CountActivePlayers<public>(?Exclude : ?player = false)<transacts> : int =
        var Count : int = 0
        for (Player : GetPlayspace().GetPlayers()):
            IsExcluded : logic =
                if (Skip := Exclude?, Player = Skip):
                    true
                else:
                    false
            if (not IsExcluded?, Player.IsActive[]):
                set Count += 1
        return Count

    RunMatchLoop<private>()<suspends> : void =
        SafeMin := Max(1, MinPlayersToStart)
        race:
            CancelLoopEvent.Await()
            loop:
                TransitionTo(match_state.WaitingForPlayers)
                OnEnterWaiting()
                WaitForMinimumPlayers(SafeMin)

                TransitionTo(match_state.Warmup)
                OnEnterWarmup()
                Sleep(Max(0.5, WarmupSeconds))

                if (CountActivePlayers() >= SafeMin):
                    set RoundNumber += 1
                    TransitionTo(match_state.Playing)
                    OnEnterPlaying()

                    race:
                        Sleep(Max(1.0, RoundDurationSeconds))
                        RoundEndedEarlyEvent.Await()

                    TransitionTo(match_state.PostRound)
                    OnEnterPostRound()
                    Sleep(Max(0.5, PostRoundSeconds))
                    TeleportAllActivePlayers(LobbyTeleporter)

    WaitForMinimumPlayers<private>(Required : int)<suspends> : void =
        loop:
            if (CountActivePlayers() >= Required):
                break
            Sleep(1.0)

    TransitionTo<private>(NextState : match_state) : void =
        set CurrentState = NextState
        if (DebugLog?):
            Print("[match_state_machine] -> {MatchStateToString(NextState)} (Round {RoundNumber})")
        StateChangedEvent.Signal(NextState)

    OnEnterWaiting() : void = {}

    OnEnterWarmup() : void = {}

    OnEnterPlaying() : void =
        TeleportAllActivePlayers(ArenaTeleporter)

    OnEnterPostRound() : void = {}

    TeleportAllActivePlayers<private>(MaybeTeleporter : ?teleporter_device) : void =
        if (Teleporter := MaybeTeleporter?):
            for (Player : GetPlayspace().GetPlayers()):
                if (Player.IsActive[]):
                    Teleporter.Teleport(Player)
