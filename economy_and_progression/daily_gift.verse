using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PERSISTENT DAILY GIFT & LOGIN STREAK NPC
# ============================================================================
# Players interact with an NPC (or Button) once per UTC day to claim scaling
# streak rewards persisted across sessions via Verse Persistence.
#
# UEFN Setup:
#   1. Place a Character Device (enable "Interactable") and assign `GiftNpc`.
#   2. Optional: assign `OptionalRewardGranter` to grant an item on claim.
#   3. Tune `BaseCoins`, `BonusCoinsPerStreakDay`, `MaxStreakDays`, `BonusTickets`.
# ============================================================================

daily_gift_save := class<final><persistable>:
    LastClaimDay : int = -1
    CurrentStreak : int = 0
    TotalClaims : int = 0

CopyDailyGiftSave<constructor>(Old : daily_gift_save)<transacts> := daily_gift_save:
    LastClaimDay := Old.LastClaimDay
    CurrentStreak := Old.CurrentStreak
    TotalClaims := Old.TotalClaims

var DailyGiftStorage : weak_map(player, daily_gift_save) = map{}

daily_gift_result<public> := struct:
    Claimed<public> : logic = false
    CoinsAwarded<public> : int = 0
    TicketsAwarded<public> : int = 0
    StreakDay<public> : int = 0

daily_gift_device<public> := class(creative_device):

    @editable
    GiftNpc : character_device = character_device{}

    @editable
    OptionalRewardGranter : ?item_granter_device = false

    @editable
    BaseCoins : int = 100

    @editable
    BonusCoinsPerStreakDay : int = 50

    @editable
    MaxStreakDays : int = 7

    @editable
    BonusTickets : int = 5

    @editable
    DebugLog : logic = false

    OnBegin<override>()<suspends> : void =
        GiftNpc.InteractedWithEvent.Subscribe(OnNpcInteracted)

    OnNpcInteracted(Agent : agent) : void =
        if (Player := player[Agent]):
            Today := Floor[GetSecondsSinceEpoch() / 86400.0] or 0
            Result := TryClaimDailyGift(Player, Today)
            if (Result.Claimed?):
                GiftNpc.PlayEmote()
                if (Granter := OptionalRewardGranter?):
                    Granter.GrantItem(Player)
                if (DebugLog?):
                    Print("[daily_gift] Claimed Day {Result.StreakDay}: +{Result.CoinsAwarded} coins, +{Result.TicketsAwarded} tickets")
            else if (DebugLog?):
                Print("[daily_gift] Already claimed today (Day {Result.StreakDay})")

    TryClaimDailyGift<public>(Player : player, Today : int) : daily_gift_result =
        Save := DailyGiftStorage[Player] or daily_gift_save{}
        if (Save.LastClaimDay = Today):
            return daily_gift_result{Claimed := false, StreakDay := Save.CurrentStreak}

        SafeMax := Max(1, MaxStreakDays)
        NewStreak :=
            if (Save.LastClaimDay = Today - 1):
                Min(Save.CurrentStreak + 1, SafeMax)
            else:
                1

        Coins := Max(0, BaseCoins + BonusCoinsPerStreakDay * (NewStreak - 1))
        UpdatedSave := daily_gift_save:
            LastClaimDay := Today
            CurrentStreak := NewStreak
            TotalClaims := Save.TotalClaims + 1
            CopyDailyGiftSave<constructor>(Save)

        if (Player.IsActive[], set DailyGiftStorage[Player] = UpdatedSave) {}

        return daily_gift_result{
            Claimed := true
            CoinsAwarded := Coins
            TicketsAwarded := Max(0, BonusTickets)
            StreakDay := NewStreak
        }
