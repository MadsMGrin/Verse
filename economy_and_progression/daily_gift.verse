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
#   4. Subscribe to `OnGiftClaimed` in your economy script to credit Coins/Tickets.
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

daily_gift_claim_info<public> := struct:
    Player<public> : player
    Result<public> : daily_gift_result

daily_gift_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:daily_gift_claim_info) : void}

daily_gift_signal_handle<internal> := class(cancelable):
    Owner<public> : daily_gift_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

daily_gift_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []daily_gift_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:daily_gift_claim_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := daily_gift_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        daily_gift_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : daily_gift_claim_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []daily_gift_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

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

    # Fired whenever a player successfully claims their daily gift.
    OnGiftClaimed<public> : daily_gift_signal = daily_gift_signal{}

    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{GiftNpc.InteractedWithEvent.Subscribe(OnNpcInteracted)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        OnGiftClaimed.Clear()

    OnNpcInteracted<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            Today := Floor[GetSecondsSinceEpoch() / 86400.0] or 0
            Result := TryClaimDailyGift(Player, Today)
            if (Result.Claimed?):
                GiftNpc.PlayEmote()
                if (DebugLog?):
                    Print("[daily_gift] Claimed Day {Result.StreakDay}: +{Result.CoinsAwarded} coins, +{Result.TicketsAwarded} tickets")
            else if (DebugLog?):
                Print("[daily_gift] Already claimed today (Day {Result.StreakDay})")

    TryClaimDailyGift<public>(Player : player, Today : int) : daily_gift_result =
        if (not Player.IsActive[]):
            return daily_gift_result{Claimed := false}

        Save := DailyGiftStorage[Player] or daily_gift_save{}
        if (Today <= Save.LastClaimDay):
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

        if (set DailyGiftStorage[Player] = UpdatedSave):
            Result := daily_gift_result{
                Claimed := true
                CoinsAwarded := Coins
                TicketsAwarded := Max(0, BonusTickets)
                StreakDay := NewStreak
            }
            if (Granter := OptionalRewardGranter?):
                Granter.GrantItem(Player)
            OnGiftClaimed.Emit(daily_gift_claim_info{Player := Player, Result := Result})
            return Result

        return daily_gift_result{Claimed := false, StreakDay := Save.CurrentStreak}

    # Clears persisted daily gift state for `Player` (useful for QA/admin).
    ResetPlayerGift<public>(Player : player) : void =
        if (Player.IsActive[], set DailyGiftStorage[Player] = daily_gift_save{}) {}
