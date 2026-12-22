using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# ECONOMY MATH TOOLKIT (UPGRADE CURVES, PAYOUTS, MULTIPLIERS & UTC ROLLOVERS)
# ============================================================================
# Pure math helpers for simulators, tycoons, and progression islands:
#   - UpgradeCost()           -> Exponential upgrade cost: Base * Growth^Level
#   - BulkUpgradeCost()       -> Total cost to buy N levels at once
#   - ScorePayout()           -> Score-to-coins payout with anti-farm cap & curve
#   - StackMultipliers()      -> Combines bonus groups: (1+A) * (1+B) * ...
#   - GetUtcDay()             -> Current UTC day number (rotates at 00:00 UTC)
#   - SecondsUntilNextUtcDay()-> Countdown seconds until next UTC midnight
#   - PickDailyIndices()      -> Deterministic daily shop / quest rotation indices
#
# UEFN Setup:
#   No devices required. Drop this file into your project and call any function
#   directly from your shop, upgrade, or reward scripts.
# ============================================================================

UpgradeCost<public>(BaseCost : float, GrowthRate : float, Level : int)<transacts> : int =
    if (BaseCost <= 0.0 or GrowthRate <= 0.0 or Level < 0):
        return 0
    Raw := BaseCost * Pow(GrowthRate, Level * 1.0)
    if (not Raw.IsFinite[]):
        return 1000000000000000000
    Round[Raw] or 1000000000000000000

BulkUpgradeCost<public>(BaseCost : float, GrowthRate : float, StartLevel : int, Count : int)<transacts> : int =
    if (Count <= 0):
        return 0
    var Total : int = 0
    for (Offset := 0..Count - 1):
        set Total += UpgradeCost(BaseCost, GrowthRate, StartLevel + Offset)
    return Total

ScorePayout<public>(Score : int, BaseReward : float, ParScore : float, MaxRatioCap : float, Curve : float, TotalMultiplier : float)<transacts> : int =
    if (Score <= 0 or ParScore <= 0.0 or BaseReward <= 0.0 or TotalMultiplier <= 0.0 or MaxRatioCap <= 0.0 or Curve <= 0.0):
        return 0
    Ratio := Min((Score * 1.0) / ParScore, MaxRatioCap)
    Raw := BaseReward * Pow(Ratio, Curve) * TotalMultiplier
    if (not Raw.IsFinite[]):
        return 0
    return Round[Raw] or 0

StackMultipliers<public>(Bonuses : []float)<transacts> : float =
    var Combined : float = 1.0
    for (Bonus : Bonuses):
        set Combined *= Max(0.0, 1.0 + Bonus)
    return Combined

GetUtcDay<public>()<reads> : int =
    Floor[GetSecondsSinceEpoch() / 86400.0] or 0

SecondsUntilNextUtcDay<public>()<reads> : int =
    Now := GetSecondsSinceEpoch()
    NextDay := (Floor[Now / 86400.0] or 0) + 1
    return Max(0, Ceil[(NextDay * 86400.0) - Now] or 0)

# Deterministic Fisher-Yates selection seeded by `Day` (distinct indices for any `PoolSize`).
PickDailyIndices<public>(Day : int, PoolSize : int, Count : int)<transacts> : []int =
    if (PoolSize <= 0 or Count <= 0):
        return array{}

    TargetCount := Min(PoolSize, Count)
    var Indices : []int = array{}
    for (Idx := 0..PoolSize - 1):
        set Indices += array{Idx}

    DayMod := Mod[Abs(Day), 2147483647] or 1
    var Seed : int = Mod[DayMod * 48271 + 12345, 2147483647] or 1
    var Chosen : []int = array{}
    for (Slot := 0..TargetCount - 1):
        set Seed = Mod[Seed * 48271 + 12345, 2147483647] or 1
        RemainingCount := PoolSize - Slot
        PickOffset := Mod[Seed, RemainingCount] or 0
        SwapIdx := Slot + PickOffset

        if (PickedIdx := Indices[SwapIdx], SlotIdx := Indices[Slot]):
            if (set Indices[Slot] = PickedIdx) {}
            if (set Indices[SwapIdx] = SlotIdx) {}
            set Chosen += array{PickedIdx}
    return Chosen

econ_example_device<public> := class(creative_device):

    @editable
    RunExampleOnStart : logic = false

    OnBegin<override>()<suspends> : void =
        if (RunExampleOnStart?):
            Print("[economy_math] Lv0={UpgradeCost(100.0, 1.25, 0)} | Lv5={UpgradeCost(100.0, 1.25, 5)} | Bulk5={BulkUpgradeCost(100.0, 1.25, 0, 5)}")
            Print("[economy_math] UTC Day={GetUtcDay()} | Next Reset in {SecondsUntilNextUtcDay()}s")
