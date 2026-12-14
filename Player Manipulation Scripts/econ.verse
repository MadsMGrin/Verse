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
# ECONOMY MATH TOOLKIT (UPGRADE CURVES, PAYOUTS, MULTIPLIERS & UTC ROLLOVERS)
# ============================================================================
# Reusable math helpers for simulators, tycoons, and progression islands:
#   - UpgradeCost()        -> Exponential upgrade cost: Base * Growth^Level
#   - BulkUpgradeCost()    -> Total cost to buy N levels at once
#   - ScorePayout()        -> Score-to-coins payout with anti-farm cap & curve
#   - StackMultipliers()   -> Combines bonus groups: (1+A) * (1+B) * ...
#   - GetUtcDay()          -> Current UTC day number (rotates at UTC midnight)
#   - SecondsUntilNextDay()-> Countdown seconds until next UTC midnight
#   - PickDailyIndices()   -> Deterministic daily shop / quest rotation indices
#
# UEFN Setup:
#   No devices or assets required. Drop this file into your project and call
#   any function directly from your game manager or shop scripts.
# ============================================================================

# Cost of a single upgrade at Level (0-based): round(Base * Growth^Level).
# Typical Growth values: 1.15 (gentle) to 1.6 (steep).
UpgradeCost<public>(BaseCost : float, GrowthRate : float, Level : int)<transacts> : int =
    Round[BaseCost * Pow(GrowthRate, Level * 1.0)] or 0

# Total cost to buy Count upgrades in a row starting at StartLevel.
BulkUpgradeCost<public>(BaseCost : float, GrowthRate : float, StartLevel : int, Count : int)<transacts> : int =
    var Total : int = 0
    for (Offset := 0..Count - 1):
        set Total += UpgradeCost(BaseCost, GrowthRate, StartLevel + Offset)
    return Total

# Converts a minigame or match Score into a currency payout with diminishing returns:
#   round(BaseReward * min(Score / ParScore, MaxRatioCap)^Curve * Multiplier)
#   - ParScore:    The score that awards BaseReward.
#   - MaxRatioCap: Anti-farm ceiling on Score / ParScore (e.g. 5.0).
#   - Curve:       < 1.0 flattens huge scores so high scorers don't break the economy (e.g. 0.75).
ScorePayout<public>(Score : int, BaseReward : float, ParScore : float, MaxRatioCap : float, Curve : float, TotalMultiplier : float)<transacts> : int =
    if (Score <= 0 or ParScore <= 0.0):
        return 0
    Ratio := Min((Score * 1.0) / ParScore, MaxRatioCap)
    return Round[BaseReward * Pow(Ratio, Curve) * TotalMultiplier] or 0

# Stacks separate bonus categories multiplicatively: (1 + BonusA) * (1 + BonusB) * ...
# Example: StackMultipliers(array{0.5, 0.25}) -> 1.5 * 1.25 = 1.875x total multiplier.
StackMultipliers<public>(Bonuses : []float)<transacts> : float =
    var Combined : float = 1.0
    for (Bonus : Bonuses):
        set Combined *= (1.0 + Bonus)
    return Combined

# Current UTC day index (days since 1970-01-01). Changes every day at 00:00 UTC.
# Store this integer in a persistable player save to detect when a new day starts.
GetUtcDay<public>()<reads> : int =
    Floor[GetSecondsSinceEpoch() / 86400.0] or 0

# Seconds remaining until the next UTC midnight (useful for "Resets in HH:MM:SS" UI).
SecondsUntilNextUtcDay<public>()<reads> : int =
    Now := GetSecondsSinceEpoch()
    NextDay := (Floor[Now / 86400.0] or 0) + 1
    return Max(0, Ceil[(NextDay * 86400.0) - Now] or 0)

# Picks up to Count unique indices from [0 .. PoolSize - 1], deterministic for a given Day.
# Every player sees the exact same daily shop or daily challenge rotation on the same day!
PickDailyIndices<public>(Day : int, PoolSize : int, Count : int)<transacts> : []int =
    var Chosen : []int = array{}
    var Step : int = 0
    loop:
        if (Chosen.Length >= Count or Chosen.Length >= PoolSize or Step > 50):
            break
        Candidate := Mod[Day * 7 + Step * 13, PoolSize] or 0
        var AlreadyPicked : logic = false
        for (Existing : Chosen, Existing = Candidate):
            set AlreadyPicked = true
        if (not AlreadyPicked?):
            set Chosen += array{Candidate}
        set Step += 1
    return Chosen

# Optional test device — prints example economy outputs to the Output Log.
econ_example_device := class(creative_device):

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Economy Toolkit Examples:")
        Lv0 := UpgradeCost(100.0, 1.35, 0)
        Lv5 := UpgradeCost(100.0, 1.35, 5)
        Buy5 := BulkUpgradeCost(100.0, 1.35, 0, 5)
        Mult := StackMultipliers(array{0.5, 0.25})
        Print("Upgrade Lv0={Lv0}, Lv5={Lv5}, Buy 5x={Buy5} | Multiplier={Mult}x | UTC Day={GetUtcDay()}")
