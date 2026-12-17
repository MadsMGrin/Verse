using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# DOUBLE LIFE (PER-PLAYER AUTO-REVIVE)
# ============================================================================
# Automatically revives each player up to `ExtraLivesPerPlayer` times when
# downed, restoring configurable Health and Shield. Multiplayer-safe: each
# player tracks their own remaining lives independently and cleans up on leave.
#
# UEFN Setup:
#   1. Place a Down But Not Out Device (enable DBNO in Island Settings).
#   2. Place this device and assign `DbnoDevice`.
#   3. Tune `ExtraLivesPerPlayer`, `ReviveDelaySeconds`, Health, and Shield.
# ============================================================================

double_life_device<public> := class(creative_device):

    @editable
    DbnoDevice : down_but_not_out_device = down_but_not_out_device{}

    @editable
    ExtraLivesPerPlayer : int = 1

    @editable
    ReviveDelaySeconds : float = 1.0

    @editable
    ReviveHealth : float = 100.0

    @editable
    ReviveShield : float = 100.0

    @editable
    DebugLog : logic = false

    var LivesRemaining : [player]int = map{}
    var RevivingNow : [player]logic = map{}

    OnBegin<override>()<suspends> : void =
        for (Player : GetPlayspace().GetPlayers()):
            InitPlayer(Player)
        GetPlayspace().PlayerAddedEvent().Subscribe(InitPlayer)
        GetPlayspace().PlayerRemovedEvent().Subscribe(CleanupPlayer)
        DbnoDevice.AgentDownedEvent.Subscribe(OnAgentDowned)

    InitPlayer(Player : player) : void =
        if (set LivesRemaining[Player] = Max(0, ExtraLivesPerPlayer)) {}

    # Call this from another script on round start or powerup pickup to refill lives.
    ResetLives<public>(Player : player) : void =
        if (set LivesRemaining[Player] = Max(0, ExtraLivesPerPlayer)) {}

    OnAgentDowned(Agent : agent) : void =
        if (Player := player[Agent]):
            if (IsReviving := RevivingNow[Player], IsReviving?):
                return
            Remaining := LivesRemaining[Player] or Max(0, ExtraLivesPerPlayer)
            if (Remaining > 0):
                if (set LivesRemaining[Player] = Remaining - 1) {}
                if (set RevivingNow[Player] = true) {}
                spawn { PerformAutoRevive(Player, Remaining - 1) }

    PerformAutoRevive(Player : player, LeftAfter : int)<suspends> : void =
        Sleep(Max(0.1, ReviveDelaySeconds))
        if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[]):
            DbnoDevice.Revive(Player)
            Sleep(0.1)
            if (Player.IsActive[], Character.IsActive[]):
                Character.SetHealth(Clamp(ReviveHealth, 1.0, 10000.0))
                Character.SetShield(Clamp(ReviveShield, 0.0, 10000.0))
                if (DebugLog?):
                    Print("[double_life] Revived player ({LeftAfter} extra life left)")
        RemoveRevivingFlag(Player)

    CleanupPlayer(LeavingPlayer : player) : void =
        var UpdatedLives : [player]int = map{}
        for (Key -> Val : LivesRemaining, Key <> LeavingPlayer):
            if (set UpdatedLives[Key] = Val) {}
        set LivesRemaining = UpdatedLives
        RemoveRevivingFlag(LeavingPlayer)

    RemoveRevivingFlag(Target : player) : void =
        var Updated : [player]logic = map{}
        for (Key -> Val : RevivingNow, Key <> Target):
            if (set Updated[Key] = Val) {}
        set RevivingNow = Updated
