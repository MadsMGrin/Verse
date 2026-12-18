using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# DOUBLE LIFE (PER-PLAYER AUTO-REVIVE)
# ============================================================================
# Automatically revives each player up to `ExtraLivesPerPlayer` times when
# downed, restoring configurable Health and Shield. Multiplayer-safe: each
# player tracks their own remaining lives independently, cancels cleanly if
# finished off before the revive delay completes, and cleans up on leave.
#
# UEFN Setup:
#   1. Place a Down But Not Out Device (enable DBNO in Island Settings).
#   2. Place this device and assign `DbnoDevice`.
#   3. Tune `ExtraLivesPerPlayer`, `ReviveDelaySeconds`, Health, and Shield.
# ============================================================================

double_life_revive_info<public> := struct:
    Player<public> : player
    LivesRemaining<public> : int

double_life_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:double_life_revive_info) : void}

double_life_signal_handle<internal> := class(cancelable):
    Owner<public> : double_life_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

double_life_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []double_life_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:double_life_revive_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := double_life_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        double_life_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : double_life_revive_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []double_life_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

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

    # Fired whenever a player is successfully auto-revived.
    OnPlayerRevived<public> : double_life_signal = double_life_signal{}

    var LivesRemaining<private> : [player]int = map{}
    var RevivingNow<private> : [player]logic = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        Playspace := GetPlayspace()
        for (Player : Playspace.GetPlayers()):
            InitPlayer(Player)
        set Subscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(InitPlayer),
            Playspace.PlayerRemovedEvent().Subscribe(CleanupPlayer),
            DbnoDevice.AgentDownedEvent.Subscribe(OnAgentDowned)
        }

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        OnPlayerRevived.Clear()
        set LivesRemaining = map{}
        set RevivingNow = map{}

    InitPlayer<private>(Player : player) : void =
        if (set LivesRemaining[Player] = Max(0, ExtraLivesPerPlayer)) {}

    # Call this from another script on round start or powerup pickup to refill lives.
    ResetLives<public>(Player : player) : void =
        if (set LivesRemaining[Player] = Max(0, ExtraLivesPerPlayer)) {}

    # Returns the remaining auto-revive charges for `Player`.
    GetLivesRemaining<public>(Player : player)<transacts> : int =
        LivesRemaining[Player] or Max(0, ExtraLivesPerPlayer)

    OnAgentDowned<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            if (IsReviving := RevivingNow[Player], IsReviving?):
                return
            Remaining := LivesRemaining[Player] or Max(0, ExtraLivesPerPlayer)
            if (Remaining > 0):
                if (set RevivingNow[Player] = true) {}
                spawn { PerformAutoRevive(Player) }

    PerformAutoRevive<private>(Player : player)<suspends> : void =
        var FinishedOff : logic = false
        if (Character := Player.GetFortCharacter[]):
            race:
                Sleep(Max(0.1, ReviveDelaySeconds))
                block:
                    Character.EliminatedEvent().Await()
                    set FinishedOff = true
        else:
            Sleep(Max(0.1, ReviveDelaySeconds))

        if (not FinishedOff?, Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[], Character.IsDownButNotOut[]):
            Remaining := LivesRemaining[Player] or Max(0, ExtraLivesPerPlayer)
            if (Remaining > 0):
                LeftAfter := Remaining - 1
                if (set LivesRemaining[Player] = LeftAfter) {}
                DbnoDevice.Revive(Player)
                Sleep(0.1)
                if (Player.IsActive[], Character.IsActive[], not Character.IsDownButNotOut[]):
                    Character.SetHealth(Clamp(ReviveHealth, 1.0, 10000.0))
                    Character.SetShield(Clamp(ReviveShield, 0.0, 10000.0))
                    OnPlayerRevived.Emit(double_life_revive_info{Player := Player, LivesRemaining := LeftAfter})
                    if (DebugLog?):
                        Print("[double_life] Revived player ({LeftAfter} extra life left)")
        RemoveRevivingFlag(Player)

    CleanupPlayer<private>(LeavingPlayer : player) : void =
        var UpdatedLives : [player]int = map{}
        for (Key -> Val : LivesRemaining, Key <> LeavingPlayer):
            if (set UpdatedLives[Key] = Val) {}
        set LivesRemaining = UpdatedLives
        RemoveRevivingFlag(LeavingPlayer)

    RemoveRevivingFlag<private>(Target : player) : void =
        var Updated : [player]logic = map{}
        for (Key -> Val : RevivingNow, Key <> Target):
            if (set Updated[Key] = Val) {}
        set RevivingNow = Updated
