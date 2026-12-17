using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# MATCH / ROUND STATE MACHINE
# ============================================================================
# Clean 4-phase game loop: WaitingForPlayers -> Warmup -> Playing -> PostRound.
# Counts only active players, aborts an active round automatically if player
# count drops below `MinPlayersToStart` (when `AbortIfUnderMinPlayers` is on),
# and exposes `StateChangedEvent` + `EndRoundEarly()` for other scripts.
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
    RoundEndedEarlyEvent : event() = event(){}

    OnBegin<override>()<suspends> : void =
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        spawn { RunMatchLoop() }

    OnPlayerRemoved(LeavingPlayer : player) : void =
        if (AbortIfUnderMinPlayers?, CurrentState = match_state.Playing):
            if (CountActivePlayers() < Max(1, MinPlayersToStart)):
                EndRoundEarly()

    EndRoundEarly<public>() : void =
        if (CurrentState = match_state.Playing):
            RoundEndedEarlyEvent.Signal()

    CountActivePlayers()<transacts> : int =
        var Count : int = 0
        for (Player : GetPlayspace().GetPlayers()):
            if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[]):
                set Count += 1
        return Count

    RunMatchLoop()<suspends> : void =
        SafeMin := Max(1, MinPlayersToStart)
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

    WaitForMinimumPlayers(Required : int)<suspends> : void =
        loop:
            if (CountActivePlayers() >= Required):
                break
            Sleep(1.0)

    TransitionTo(NextState : match_state) : void =
        set CurrentState = NextState
        if (DebugLog?):
            Print("[match_state_machine] -> {MatchStateToString(NextState)} (Round {RoundNumber})")
        StateChangedEvent.Signal(NextState)

    OnEnterWaiting() : void = {}

    OnEnterWarmup() : void = {}

    OnEnterPlaying() : void =
        TeleportAllActivePlayers(ArenaTeleporter)

    OnEnterPostRound() : void = {}

    TeleportAllActivePlayers(MaybeTeleporter : ?teleporter_device) : void =
        if (Teleporter := MaybeTeleporter?):
            for (Player : GetPlayspace().GetPlayers()):
                if (Player.IsActive[]):
                    Teleporter.Teleport(Player)
