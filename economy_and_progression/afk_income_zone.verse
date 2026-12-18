using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# AFK PASSIVE INCOME ZONE
# ============================================================================
# Pays alive players automatically at a set interval while standing inside a
# Mutator Zone. Uses a per-player generation counter so rapid enter/exit
# toggling can NEVER spawn duplicate payout loops.
#
# UEFN Setup:
#   1. Place a Mutator Zone Device around your AFK area and assign `IncomeZone`.
#   2. Optional: assign `OptionalItemGranter` (grants 1 configured item stack per
#      tick; note: Fortnite Item Granters grant their configured stack size,
#      while `RewardAmount * BonusMultiplier` tracks your Verse currency).
#   3. Pair with `ui_hud/floaters.verse` -> `ShowFloater(Player, "+10", NamedColors.Gold)`.
# ============================================================================

afk_income_tick_info<public> := struct:
    Player<public> : player
    Payout<public> : int
    SessionTotal<public> : int

afk_income_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:afk_income_tick_info) : void}

afk_income_signal_handle<internal> := class(cancelable):
    Owner<public> : afk_income_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

afk_income_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []afk_income_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:afk_income_tick_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := afk_income_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        afk_income_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : afk_income_tick_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []afk_income_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

afk_income_zone_device<public> := class(creative_device):

    @editable
    IncomeZone : mutator_zone_device = mutator_zone_device{}

    @editable
    OptionalItemGranter : ?item_granter_device = false

    @editable
    RewardAmount : int = 10

    @editable
    IntervalSeconds : float = 5.0

    @editable
    BonusMultiplier : float = 1.0

    @editable
    DebugLog : logic = false

    # Fired whenever a player receives a passive income tick.
    OnIncomeTick<public> : afk_income_signal = afk_income_signal{}

    # Generation ID increments on every enter/exit/leave so an old sleeping loop
    # automatically exits even if the player re-enters before its Sleep finishes.
    var ZoneGeneration<private> : [player]int = map{}
    var PlayersInZone<private> : [player]logic = map{}
    var SessionEarned<private> : [player]int = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{
            IncomeZone.AgentEntersEvent.Subscribe(OnPlayerEnteredZone),
            IncomeZone.AgentExitsEvent.Subscribe(OnPlayerExitedZone),
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerDisconnected)
        }

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        OnIncomeTick.Clear()
        set ZoneGeneration = map{}
        set PlayersInZone = map{}
        set SessionEarned = map{}

    OnPlayerEnteredZone<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            if (IsInside := PlayersInZone[Player], IsInside?):
                return
            NextGen := (ZoneGeneration[Player] or 0) + 1
            if (set ZoneGeneration[Player] = NextGen) {}
            if (set PlayersInZone[Player] = true) {}
            if (DebugLog?):
                Print("[afk_income_zone] Player entered AFK zone")
            spawn { PassiveIncomeLoop(Player, NextGen) }

    OnPlayerExitedZone<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            NextGen := (ZoneGeneration[Player] or 0) + 1
            if (set ZoneGeneration[Player] = NextGen) {}
            if (set PlayersInZone[Player] = false) {}

    OnPlayerDisconnected<private>(LeavingPlayer : player) : void =
        var UpdatedGen : [player]int = map{}
        for (Key -> Val : ZoneGeneration, Key <> LeavingPlayer):
            if (set UpdatedGen[Key] = Val) {}
        set ZoneGeneration = UpdatedGen

        var UpdatedIn : [player]logic = map{}
        for (Key -> Val : PlayersInZone, Key <> LeavingPlayer):
            if (set UpdatedIn[Key] = Val) {}
        set PlayersInZone = UpdatedIn

        var UpdatedEarned : [player]int = map{}
        for (Key -> Val : SessionEarned, Key <> LeavingPlayer):
            if (set UpdatedEarned[Key] = Val) {}
        set SessionEarned = UpdatedEarned

    PassiveIncomeLoop<private>(Player : player, ExpectedGen : int)<suspends> : void =
        SafeInterval := Max(0.5, IntervalSeconds)
        loop:
            Sleep(SafeInterval)
            if (CurrentGen := ZoneGeneration[Player], CurrentGen = ExpectedGen, IsInside := PlayersInZone[Player], IsInside?, Player.IsActive[]):
                if (Character := Player.GetFortCharacter[], Character.IsActive[], not Character.IsDownButNotOut[]):
                    GrantPassiveReward(Player)
            else:
                break

    GrantPassiveReward<private>(Player : player) : void =
        Payout := Max(0, Round[(RewardAmount * 1.0) * Max(0.0, BonusMultiplier)] or RewardAmount)
        NewTotal := (SessionEarned[Player] or 0) + Payout
        if (set SessionEarned[Player] = NewTotal) {}

        if (Granter := OptionalItemGranter?):
            Granter.GrantItem(Player)

        OnIncomeTick.Emit(afk_income_tick_info{Player := Player, Payout := Payout, SessionTotal := NewTotal})
        if (DebugLog?):
            Print("[afk_income_zone] +{Payout} (Session total: {NewTotal})")

    GetSessionEarned<public>(Player : player)<transacts> : int =
        SessionEarned[Player] or 0

    IsPlayerInZone<public>(Player : player)<transacts> : logic =
        PlayersInZone[Player] or false
