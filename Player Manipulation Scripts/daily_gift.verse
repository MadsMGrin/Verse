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
# DAILY GIFT & LOGIN STREAK NPC (PERSISTENT ACROSS SESSIONS)
# ============================================================================
# Players interact with a Character Device (NPC) once per UTC day to claim a
# daily gift. Coming back on consecutive days builds a streak (up to 7 days)
# that increases the coin reward!
#
# UEFN Setup:
#   1. Place a Character Device in your lobby (e.g. a Receptionist / Shopkeeper)
#      and enable "Can Interact" on it (or swap it for a Button Device).
#   2. Place this Verse device in your level and assign the Character Device
#      to `GiftNpc` in the Details panel.
#   3. Tune BaseCoins, BonusCoinsPerStreakDay, MaxStreakDays, and BonusTickets.
#   4. Hook your own currency / toast UI inside OnGiftClaimed()!
#
# Official Epic Documentation (Using Persistable Data in Verse):
#   https://dev.epicgames.com/documentation/en-us/uefn/using-persistable-data-in-verse
# ============================================================================

# Persistable save data tracking the last UTC day each player claimed their gift.
daily_gift_save := class<final><persistable>:
    LastClaimDay : int = -1
    CurrentStreak : int = 0
    TotalClaims : int = 0

CopyDailyGiftSave<constructor>(Old : daily_gift_save)<transacts> := daily_gift_save:
    LastClaimDay := Old.LastClaimDay
    CurrentStreak := Old.CurrentStreak
    TotalClaims := Old.TotalClaims

var DailyGiftStorage : weak_map(player, daily_gift_save) = map{}

# Result returned when a player attempts to claim today's gift.
daily_gift_result<public> := struct:
    Claimed<public> : logic = false
    CoinsAwarded<public> : int = 0
    TicketsAwarded<public> : int = 0
    StreakDay<public> : int = 0

daily_gift_device := class(creative_device):

    # The NPC players interact with to claim their daily gift.
    @editable
    GiftNpc : character_device = character_device{}

    # Base coins granted on Streak Day 1.
    @editable
    BaseCoins : int = 100

    # Extra coins added for each consecutive day in the player's streak.
    @editable
    BonusCoinsPerStreakDay : int = 50

    # Maximum streak length before the bonus caps out.
    @editable
    MaxStreakDays : int = 7

    # Flat bonus tickets granted with every daily claim.
    @editable
    BonusTickets : int = 5

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Daily Gift NPC Script Started")
        GiftNpc.InteractedWithEvent.Subscribe(OnNpcInteracted)

    OnNpcInteracted(Agent : agent) : void =
        if (Player := player[Agent]):
            Today := Floor[GetSecondsSinceEpoch() / 86400.0] or 0
            Result := TryClaimDailyGift(Player, Today)

            if (Result.Claimed?):
                # Celebrate with the NPC's emote!
                GiftNpc.PlayEmote()
                Print("Daily Gift Claimed! Streak Day {Result.StreakDay}: +{Result.CoinsAwarded} Coins, +{Result.TicketsAwarded} Tickets")
                # Tip: Pair this with UI Scripts/toasts.verse -> ShowToast(Player, ...)
            else:
                Print("Daily Gift already claimed today (Streak Day {Result.StreakDay}). Come back tomorrow!")

    # Pure claim check + persistent save update.
    TryClaimDailyGift<public>(Player : player, Today : int) : daily_gift_result =
        Save := DailyGiftStorage[Player] or daily_gift_save{}

        # Already claimed today -> deny duplicate claim.
        if (Save.LastClaimDay = Today):
            return daily_gift_result{Claimed := false, StreakDay := Save.CurrentStreak}

        # Consecutive day? Increment streak up to MaxStreakDays; otherwise reset to Day 1.
        NewStreak := if (Save.LastClaimDay = Today - 1):
            Min(Save.CurrentStreak + 1, MaxStreakDays)
        else:
            1

        Coins := BaseCoins + BonusCoinsPerStreakDay * (NewStreak - 1)

        UpdatedSave := daily_gift_save:
            LastClaimDay := Today
            CurrentStreak := NewStreak
            TotalClaims := Save.TotalClaims + 1
            CopyDailyGiftSave<constructor>(Save)

        if (Player.IsActive[], set DailyGiftStorage[Player] = UpdatedSave) {}

        return daily_gift_result{
            Claimed := true
            CoinsAwarded := Coins
            TicketsAwarded := BonusTickets
            StreakDay := NewStreak
        }
