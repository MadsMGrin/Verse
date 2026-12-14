using { /Fortnite.com/Devices }
using { /Verse.org/Random }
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
# WEIGHTED RNG (RARITY / LOOT ROLLER WITH LUCK & PITY)
# ============================================================================
# How it works:
#   - Give each reward an Id and a Weight (higher weight = more common).
#   - Order your table from MOST COMMON (first) to RAREST (last).
#   - RollWeighted()     -> Normal weighted random roll.
#   - RollWeightedLuck() -> Boosts later (rarer) entries based on a Luck value.
#   - Pity counter       -> Guarantees the rarest item after N misses in a row.
#
# UEFN Setup:
#   1. Place this device in your level.
#   2. Assign a Button Device to TestButton to test rolls in-game.
#   3. Check the Output Log (or in-game Print) to see what you rolled.
# ============================================================================

# One entry in a weighted loot / rarity table.
weighted_entry<public> := struct:
    Id<public> : string
    Weight<public> : float

# Picks a random index using the provided weights (probability = Weight / TotalWeight).
# If all weights are <= 0, falls back to an equal chance for every entry.
PickWeightedIndex<public>(Weights : []float)<transacts> : int =
    if (Weights.Length = 0):
        return 0

    # Add up all positive weights.
    var TotalWeight : float = 0.0
    for (Weight : Weights):
        if (Weight > 0.0):
            set TotalWeight += Weight

    if (TotalWeight <= 0.0):
        return GetRandomInt(0, Weights.Length - 1)

    # Pick a random point along [0, TotalWeight] and find which bucket it lands in.
    Roll := GetRandomFloat(0.0, TotalWeight)
    var RunningTotal : float = 0.0
    var PickedIndex : int = Weights.Length - 1
    var Found : logic = false

    for (Index -> Weight : Weights, not Found?):
        if (Weight > 0.0):
            set RunningTotal += Weight
        if (Roll < RunningTotal):
            set PickedIndex = Index
            set Found = true

    return PickedIndex

# Standard weighted roll. Returns the winning entry's Id (or "" if the table is empty).
RollWeighted<public>(Table : []weighted_entry)<transacts> : string =
    var Weights : []float = array{}
    for (Entry : Table):
        set Weights += array{Entry.Weight}

    Index := PickWeightedIndex(Weights)
    if (Winner := Table[Index]):
        return Winner.Id
    return ""

# Luck-boosted weighted roll.
# Luck = 0.0 means normal odds. Higher Luck boosts entries further down the table (rarer items).
# Example: Luck = 0.5 multiplies index 0 by 1.0x, index 1 by 1.5x, index 2 by 2.25x, etc.
RollWeightedWithLuck<public>(Table : []weighted_entry, Luck : float)<transacts> : string =
    SafeLuck := Max(0.0, Luck)
    var BoostedWeights : []float = array{}
    for (TierIndex -> Entry : Table):
        BoostedWeight := Entry.Weight * Pow(1.0 + SafeLuck, TierIndex * 1.0)
        set BoostedWeights += array{BoostedWeight}

    PickedIndex := PickWeightedIndex(BoostedWeights)
    if (Winner := Table[PickedIndex]):
        return Winner.Id
    return ""

# Example Creative Device showing how to use weighted RNG + a per-player pity counter.
rng_example_device := class(creative_device):

    @editable
    TestButton : button_device = button_device{}

    # Set > 0 to boost rarer drops (e.g. 0.5 = +50% luck per rarity tier).
    @editable
    LuckBonus : float = 0.0

    # Guarantees the last (rarest) item after this many misses in a row.
    @editable
    PityThreshold : int = 10

    # Example rarity table ordered from Common -> Mythic.
    RarityTable : []weighted_entry = array:
        weighted_entry{Id := "Common", Weight := 65.0}
        weighted_entry{Id := "Rare", Weight := 25.0}
        weighted_entry{Id := "Epic", Weight := 8.0}
        weighted_entry{Id := "Mythic", Weight := 2.0}

    # Tracks how many rolls in a row each player has missed the rarest item.
    var MissesByPlayer : [player]int = map{}

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Weighted RNG Script Started")
        TestButton.InteractedWithEvent.Subscribe(OnTestButtonPressed)

    OnTestButtonPressed(Agent : agent) : void =
        if (Player := player[Agent]):
            Result := RollWithPity(Player)
            Print("Rolled: {Result}")

    # Rolls using LuckBonus, or guarantees the rarest item once PityThreshold is reached.
    RollWithPity(Player : player) : string =
        RarestId :=
            if (LastEntry := RarityTable[RarityTable.Length - 1]):
                LastEntry.Id
            else:
                ""
        CurrentMisses := MissesByPlayer[Player] or 0

        Result :=
            if (PityThreshold > 0 and CurrentMisses >= PityThreshold - 1):
                RarestId
            else:
                RollWeightedWithLuck(RarityTable, LuckBonus)

        # Reset pity on a rarest drop; otherwise add 1 miss.
        NextMisses :=
            if (Result = RarestId):
                0
            else:
                CurrentMisses + 1
        if (set MissesByPlayer[Player] = NextMisses) {}

        return Result
