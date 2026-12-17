using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# AFK PASSIVE INCOME ZONE
# ============================================================================
# Pays players automatically at a set interval while standing inside a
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

    # Generation ID increments on every enter/exit/leave so an old sleeping loop
    # automatically exits even if the player re-enters before its Sleep finishes.
    var ZoneGeneration : [player]int = map{}
    var PlayersInZone : [player]logic = map{}
    var SessionEarned : [player]int = map{}

    OnBegin<override>()<suspends> : void =
        IncomeZone.AgentEntersEvent.Subscribe(OnPlayerEnteredZone)
        IncomeZone.AgentExitsEvent.Subscribe(OnPlayerExitedZone)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerDisconnected)

    OnPlayerEnteredZone(Agent : agent) : void =
        if (Player := player[Agent]):
            if (IsInside := PlayersInZone[Player], IsInside?):
                return
            NextGen := (ZoneGeneration[Player] or 0) + 1
            if (set ZoneGeneration[Player] = NextGen) {}
            if (set PlayersInZone[Player] = true) {}
            if (DebugLog?):
                Print("[afk_income_zone] Player entered AFK zone")
            spawn { PassiveIncomeLoop(Player, NextGen) }

    OnPlayerExitedZone(Agent : agent) : void =
        if (Player := player[Agent]):
            NextGen := (ZoneGeneration[Player] or 0) + 1
            if (set ZoneGeneration[Player] = NextGen) {}
            if (set PlayersInZone[Player] = false) {}

    OnPlayerDisconnected(LeavingPlayer : player) : void =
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

    PassiveIncomeLoop(Player : player, ExpectedGen : int)<suspends> : void =
        SafeInterval := Max(0.5, IntervalSeconds)
        loop:
            Sleep(SafeInterval)
            if (CurrentGen := ZoneGeneration[Player], CurrentGen = ExpectedGen, IsInside := PlayersInZone[Player], IsInside?, Player.IsActive[]):
                GrantPassiveReward(Player)
            else:
                break

    GrantPassiveReward(Player : player) : void =
        Payout := Max(0, Round[(RewardAmount * 1.0) * Max(0.0, BonusMultiplier)] or RewardAmount)
        NewTotal := (SessionEarned[Player] or 0) + Payout
        if (set SessionEarned[Player] = NewTotal) {}

        if (Granter := OptionalItemGranter?):
            Granter.GrantItem(Player)

        if (DebugLog?):
            Print("[afk_income_zone] +{Payout} (Session total: {NewTotal})")

    GetSessionEarned<public>(Player : player)<transacts> : int =
        SessionEarned[Player] or 0
