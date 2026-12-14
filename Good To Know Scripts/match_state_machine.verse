using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

#    _______ .______    __  .__   __.  _______ .______   .__   __.     ______ .______    _______     ___   .___________. _______     _____.
#   /  _____||   _  \  |  | |  \ |  | |   ____||   _  \  |  \ |  |    /      ||   _  \  |   ____|   /   \  |           ||   ____|   /     |
#  |  |  __  |  |_)  | |  | |   \|  | |  |__   |  |_)  | |   \|  |   |  ,----'|  |_)  | |  |__     /  ^  \ `---|  |----`|  |__     |   (--`
#  |  | |_ | |      /  |  | |  . `  | |   __|  |      /  |  . `  |   |  |     |      /  |   __|   /  /_\  \    |  |     |   __|     \   \  
#  |  |__| | |  |\  \-.|  | |  |\   | |  |____ |  |\  \-.|  |\   |   |  `----.|  |\  \-.|  |____ /  _____  \   |  |     |  |____  .--)   | 
#   \______| | _| `.__||__| |__| \__| |_______|| _| `.__||__| \__|    \______|| _| `.__||_______/__/     \__\  |__|     |_______| |_____/  

#Discord: @Grinern
#Twitter: @GrinernCreates
#Youtube: @GrinernCreates

# ============================================================================
# MATCH STATE MACHINE (WAITING -> WARMUP -> PLAYING -> POST-ROUND)
# ============================================================================
# A clean, enum-driven game loop for PvP, Zone Wars, and minigame islands.
# Cycles automatically through:
#   1. WaitingForPlayers -> Waits until enough players are in the session.
#   2. Warmup            -> Short countdown before the round begins.
#   3. Playing           -> Teleports everyone to the arena & runs the round.
#   4. PostRound         -> Short celebration/scoreboard pause, then loops back.
#
# UEFN Setup:
#   1. Place this Verse device in your level.
#   2. Tune `MinPlayersToStart`, `WarmupSeconds`, `RoundDurationSeconds`, and
#      `PostRoundSeconds` in the Details panel.
#   3. Optional: Assign `ArenaTeleporter` and `LobbyTeleporter` to automatically
#      move all players between your lobby and arena each round.
#   4. Put your own round start/end logic inside `OnEnterPlaying()` and
#      `OnEnterPostRound()`, or listen to `StateChangedEvent.Await()` from
#      another Verse script!
#
# Official Epic Documentation (Enums & Concurrency in Verse):
#   - Enums in Verse:
#     https://dev.epicgames.com/documentation/en-us/uefn/enum-in-verse
#   - Events & Concurrency:
#     https://dev.epicgames.com/documentation/en-us/uefn/concurrency-overview-in-verse
# ============================================================================

# Every phase a match can be in.
match_state<public> := enum:
    WaitingForPlayers
    Warmup
    Playing
    PostRound

# Converts a match_state enum into a readable label for logs or UI.
MatchStateToString<public>(State : match_state)<computes> : string =
    case (State):
        match_state.WaitingForPlayers => "Waiting For Players"
        match_state.Warmup => "Warmup"
        match_state.Playing => "Playing"
        match_state.PostRound => "Post-Round"

match_state_machine := class(creative_device):

    # Minimum number of active players required to leave the Waiting phase.
    @editable
    MinPlayersToStart : int = 1

    # Countdown duration before teleporting players into the arena.
    @editable
    WarmupSeconds : float = 10.0

    # Active round duration in seconds.
    @editable
    RoundDurationSeconds : float = 120.0

    # Cooldown / scoreboard pause after a round ends before the next one begins.
    @editable
    PostRoundSeconds : float = 8.0

    # Optional: teleports all players here when Playing starts.
    @editable
    ArenaTeleporter : ?teleporter_device = false

    # Optional: teleports all players back here when PostRound finishes.
    @editable
    LobbyTeleporter : ?teleporter_device = false

    # Current state — read this from other scripts to check if a round is active.
    var CurrentState<public> : match_state = match_state.WaitingForPlayers

    # Current round counter (increments every time Playing begins).
    var RoundNumber<public> : int = 0

    # Other Verse scripts can `Await()` this event to react to every state change.
    StateChangedEvent<public> : event(match_state) = event(match_state){}

    # Internal signal to end an active round early (e.g. last player standing).
    RoundEndedEarlyEvent : event() = event(){}

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Match State Machine Started")
        spawn { RunMatchLoop() }

    # Call this from another script if a win condition ends the round early!
    EndRoundEarly<public>() : void =
        if (CurrentState = match_state.Playing):
            RoundEndedEarlyEvent.Signal()

    # Main state loop — runs forever for the lifetime of the session.
    RunMatchLoop()<suspends> : void =
        loop:
            # 1. WAITING FOR PLAYERS
            TransitionTo(match_state.WaitingForPlayers)
            OnEnterWaiting()
            WaitForMinimumPlayers()

            # 2. WARMUP
            TransitionTo(match_state.Warmup)
            OnEnterWarmup()
            Sleep(WarmupSeconds)

            # Re-check player count in case someone left during warmup.
            if (GetPlayspace().GetPlayers().Length < MinPlayersToStart):
                Print("Not enough players after warmup — returning to Waiting.")
            else:
                # 3. PLAYING
                set RoundNumber += 1
                TransitionTo(match_state.Playing)
                OnEnterPlaying()

                # Wait until either the round timer finishes OR EndRoundEarly() is called.
                race:
                    Sleep(RoundDurationSeconds)
                    RoundEndedEarlyEvent.Await()

                # 4. POST-ROUND
                TransitionTo(match_state.PostRound)
                OnEnterPostRound()
                Sleep(PostRoundSeconds)

                # Return everyone to the lobby before starting the next cycle.
                TeleportAllPlayers(LobbyTeleporter)

    # Polls once per second until at least MinPlayersToStart are in the session.
    WaitForMinimumPlayers()<suspends> : void =
        loop:
            PlayerCount := GetPlayspace().GetPlayers().Length
            if (PlayerCount >= MinPlayersToStart):
                break
            Sleep(1.0)

    # Updates CurrentState, logs the transition, and notifies listeners.
    TransitionTo(NextState : match_state) : void =
        set CurrentState = NextState
        Print("[MatchState] -> {MatchStateToString(NextState)} (Round {RoundNumber})")
        StateChangedEvent.Signal(NextState)

    # ========================================================================
    # PHASE HOOKS — Add your own game-specific logic inside these 4 methods!
    # ========================================================================

    OnEnterWaiting() : void =
        Print("Waiting for at least {MinPlayersToStart} player(s)...")

    OnEnterWarmup() : void =
        Print("Round starting in {WarmupSeconds}s! Get ready.")

    OnEnterPlaying() : void =
        Print("Round {RoundNumber} LIVE!")
        TeleportAllPlayers(ArenaTeleporter)

    OnEnterPostRound() : void =
        Print("Round {RoundNumber} finished! Next round in {PostRoundSeconds}s.")

    # Helper to teleport every active player to an optional Teleporter Device.
    TeleportAllPlayers(MaybeTeleporter : ?teleporter_device) : void =
        if (Teleporter := MaybeTeleporter?):
            for (Player : GetPlayspace().GetPlayers()):
                Teleporter.Teleport(Player)
