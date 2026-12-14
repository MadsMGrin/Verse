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
# AFK / PASSIVE INCOME ZONE
# ============================================================================
# Players who stand inside a Mutator Zone automatically earn currency every
# few seconds. Supports an optional VIP/Event multiplier and cleans up safely
# if a player leaves the zone or disconnects.
#
# UEFN Setup:
#   1. Place a Mutator Zone Device in your AFK / lounge area and size it to
#      cover the floor where players stand.
#   2. Place this Verse device in your level and assign the Mutator Zone to
#      `IncomeZone` in the Details panel.
#   3. Optional: Assign an `ItemGranter` (e.g. Gold Coins) or `Accolades`
#      device, or hook your own Verse economy inside `GrantPassiveReward()`.
#   4. Tune `RewardAmount`, `IntervalSeconds`, and `BonusMultiplier`.
#
# Official Epic Documentation (Mutator Zone Device):
#   https://dev.epicgames.com/documentation/en-us/fortnite-creative/using-mutator-zone-devices-in-fortnite-creative
# ============================================================================

afk_income_zone := class(creative_device):

    # The area players stand inside to earn passive income.
    @editable
    IncomeZone : mutator_zone_device = mutator_zone_device{}

    # Optional: grants a Fortnite item (like Gold) every tick if assigned.
    @editable
    OptionalItemGranter : ?item_granter_device = false

    # Base amount earned each interval.
    @editable
    RewardAmount : int = 10

    # How many seconds between each payout while standing in the zone.
    @editable
    IntervalSeconds : float = 5.0

    # Multiplier for events or VIP zones (1.0 = normal, 2.0 = double income).
    @editable
    BonusMultiplier : float = 1.0

    # Tracks which players are currently inside the AFK zone.
    var PlayersInZone : [player]logic = map{}

    # Tracks total passive currency earned per player this session.
    var SessionEarned : [player]int = map{}

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates AFK Income Zone Started")

        IncomeZone.AgentEntersEvent.Subscribe(OnPlayerEnteredZone)
        IncomeZone.AgentExitsEvent.Subscribe(OnPlayerExitedZone)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerDisconnected)

    OnPlayerEnteredZone(Agent : agent) : void =
        if (Player := player[Agent]):
            # Avoid starting a duplicate loop if the player is already tracked.
            if (IsInside := PlayersInZone[Player], IsInside?):
                return

            if (set PlayersInZone[Player] = true) {}
            Print("Entered AFK Income Zone!")
            spawn { PassiveIncomeLoop(Player) }

    OnPlayerExitedZone(Agent : agent) : void =
        if (Player := player[Agent]):
            if (set PlayersInZone[Player] = false) {}
            Print("Exited AFK Income Zone.")

    OnPlayerDisconnected(Player : player) : void =
        if (set PlayersInZone[Player] = false) {}

    # Pays the player every IntervalSeconds until they step out of the zone.
    PassiveIncomeLoop(Player : player)<suspends> : void =
        SafeInterval := Max(0.5, IntervalSeconds)

        loop:
            Sleep(SafeInterval)

            # Stop the loop if the player left the zone or disconnected.
            if (IsInside := PlayersInZone[Player], IsInside?, Player.IsActive[]):
                GrantPassiveReward(Player)
            else:
                break

    GrantPassiveReward(Player : player) : void =
        Payout := Round[(RewardAmount * 1.0) * BonusMultiplier] or RewardAmount
        PreviousTotal := SessionEarned[Player] or 0
        NewTotal := PreviousTotal + Payout

        if (set SessionEarned[Player] = NewTotal) {}

        # If an Item Granter was wired up in UEFN, grant the item too.
        if (Granter := OptionalItemGranter?):
            Granter.GrantItem(Player)

        Print("AFK Income: +{Payout} (Session Total: {NewTotal})")
        # Tip: Pair this with UI Scripts/floaters.verse -> ShowFloater(Player, "+{Payout}", NamedColors.Gold)
