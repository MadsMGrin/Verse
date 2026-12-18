using { /Fortnite.com/Devices }
using { /Verse.org/Random }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# WEIGHTED RNG, LUCK SCALING & PITY COUNTER
# ============================================================================
# Reusable weighted drop-table toolkit for crates, eggs, gacha, and loot:
#   - PickWeightedIndex(Weights)            -> Random index weighted by float array
#   - RollWeighted(Table)                   -> Returns winning Id string
#   - RollWeightedWithLuck(Table, Luck)     -> Exponentially boosts rarer tiers
#   - rng_example_device                    -> Drop-in device with pity guarantee
#
# UEFN Setup:
#   Call the pure functions directly, or place `rng_example_device` with an
#   optional Button Device to test Luck & Pity rolls in-game.
# ============================================================================

weighted_entry<public> := struct:
    Id<public> : string
    Weight<public> : float

PickWeightedIndex<public>(Weights : []float)<transacts> : int =
    if (Weights.Length = 0):
        return 0

    var TotalWeight : float = 0.0
    var LastPositiveIndex : int = 0
    for (Index -> Weight : Weights):
        if (Weight > 0.0):
            set TotalWeight += Weight
            set LastPositiveIndex = Index

    if (TotalWeight <= 0.0):
        return GetRandomInt(0, Weights.Length - 1)

    Roll := GetRandomFloat(0.0, TotalWeight)
    var RunningTotal : float = 0.0
    var PickedIndex : int = LastPositiveIndex
    var Found : logic = false

    for (Index -> Weight : Weights, not Found?):
        if (Weight > 0.0):
            set RunningTotal += Weight
            if (Roll < RunningTotal):
                set PickedIndex = Index
                set Found = true

    return PickedIndex

RollWeighted<public>(Table : []weighted_entry)<transacts> : string =
    var Weights : []float = array{}
    for (Entry : Table):
        set Weights += array{Entry.Weight}

    Index := PickWeightedIndex(Weights)
    if (Winner := Table[Index]):
        return Winner.Id
    return ""

# Note: `Table` should be ordered from most common (index 0) to rarest (last index)
# because `Luck` boosts weights exponentially by `TierIndex`.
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

rng_example_device<public> := class(creative_device):

    @editable
    OptionalTestButton : ?button_device = false

    @editable
    LuckBonus : float = 0.0

    @editable
    PityThreshold : int = 10

    RarityTable : []weighted_entry = array:
        weighted_entry{Id := "Common", Weight := 65.0}
        weighted_entry{Id := "Rare", Weight := 25.0}
        weighted_entry{Id := "Epic", Weight := 8.0}
        weighted_entry{Id := "Mythic", Weight := 2.0}

    var MissesByPlayer<private> : [player]int = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)}
        if (Btn := OptionalTestButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnTestButtonPressed)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        set MissesByPlayer = map{}

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        var Updated : [player]int = map{}
        for (Key -> Val : MissesByPlayer, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set MissesByPlayer = Updated

    OnTestButtonPressed<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            Result := RollWithPity(Player)
            Print("[weighted_rng] Rolled: {Result}")

    RollWithPity<public>(Player : player) : string =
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

        NextMisses :=
            if (Result = RarestId):
                0
            else:
                CurrentMisses + 1
        if (set MissesByPlayer[Player] = NextMisses) {}
        return Result
