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
# PERSISTENT DAILY CHALLENGES SYSTEM (AUTO-ROTATING AT UTC MIDNIGHT)
# ============================================================================
# Gives every player 3 daily challenges drawn deterministically from a pool,
# saves their progress across sessions with Verse Persistence, automatically
# resets progress when a new UTC day starts, and auto-claims rewards!
#
# UEFN Setup:
#   1. Place this Verse device in your level.
#   2. Wire TestProgressButton (simulates completing a run/action) and
#      ShowStatusButton (prints today's 3 challenges and progress).
#   3. In your real game, call RecordChallengeProgress(Player, "coins", 150)
#      whenever a player finishes a match, mines ore, or gets an elimination!
#
# Official Epic Documentation (Using Persistable Data in Verse):
#   https://dev.epicgames.com/documentation/en-us/uefn/using-persistable-data-in-verse
# ============================================================================

# Definition of one daily challenge.
# Kind "best"  -> reach Target in a single run (e.g. score 500 in one game).
# Kind "total" -> accumulate Target across runs (e.g. play 3 matches).
daily_challenge_def<public> := struct:
    ActivityId<public> : string
    Kind<public> : string
    Target<public> : int
    RewardTickets<public> : int
    Label<public> : string

# Persistable save record stored per player across sessions.
daily_challenge_save := class<final><persistable>:
    SavedUtcDay : int = -1
    # Stores "p0", "p1", "p2" for progress and "c0", "c1", "c2" (1 = claimed).
    ProgressMap : [string]int = map{}
    TotalTicketsEarned : int = 0

CopyDailyChallengeSave<constructor>(Old : daily_challenge_save)<transacts> := daily_challenge_save:
    SavedUtcDay := Old.SavedUtcDay
    ProgressMap := Old.ProgressMap
    TotalTicketsEarned := Old.TotalTicketsEarned

# One persistent weak_map per module (UEFN allows up to 6 persistent vars per project).
var DailyChallengeStorage : weak_map(player, daily_challenge_save) = map{}

daily_challenges_device := class(creative_device):

    @editable
    TestProgressButton : button_device = button_device{}

    @editable
    ShowStatusButton : button_device = button_device{}

    # How many challenges are active each day.
    DailyChallengeCount : int = 3

    # Pool of possible challenges — edit this list to match your island!
    ChallengePool : []daily_challenge_def = array:
        daily_challenge_def{ActivityId := "match", Kind := "total", Target := 3, RewardTickets := 15, Label := "Play 3 matches"}
        daily_challenge_def{ActivityId := "match", Kind := "best", Target := 500, RewardTickets := 20, Label := "Score 500 in one match"}
        daily_challenge_def{ActivityId := "elims", Kind := "total", Target := 10, RewardTickets := 25, Label := "Get 10 eliminations"}
        daily_challenge_def{ActivityId := "coins", Kind := "total", Target := 250, RewardTickets := 15, Label := "Collect 250 coins"}
        daily_challenge_def{ActivityId := "coins", Kind := "best", Target := 100, RewardTickets := 20, Label := "Collect 100 coins in one run"}

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Daily Challenges Script Started")
        TestProgressButton.InteractedWithEvent.Subscribe(OnTestProgress)
        ShowStatusButton.InteractedWithEvent.Subscribe(OnShowStatus)

    OnTestProgress(Agent : agent) : void =
        if (Player := player[Agent]):
            Earned := RecordChallengeProgress(Player, "match", 1)
            if (Earned > 0):
                Print("Daily Challenge Complete! Earned +{Earned} Tickets!")
            else:
                Print("Recorded +1 match progress toward today's challenges.")

    OnShowStatus(Agent : agent) : void =
        if (Player := player[Agent]):
            Print(FormatDailyStatus(Player))

    # Current UTC day number (rotates every day at 00:00 UTC).
    CurrentUtcDay()<reads> : int =
        Floor[GetSecondsSinceEpoch() / 86400.0] or 0

    # Returns today's 3 challenges (same for every player on the same UTC day).
    GetTodaysChallenges(Day : int)<transacts> : []daily_challenge_def =
        var Out : []daily_challenge_def = array{}
        var UsedIndices : []int = array{}
        var Step : int = 0
        loop:
            if (Out.Length >= DailyChallengeCount or Out.Length >= ChallengePool.Length or Step > 50):
                break
            Idx := Mod[Day * 7 + Step * 13, ChallengePool.Length] or 0
            var AlreadyUsed : logic = false
            for (U : UsedIndices, U = Idx):
                set AlreadyUsed = true
            if (not AlreadyUsed?, Def := ChallengePool[Idx]):
                set Out += array{Def}
                set UsedIndices += array{Idx}
            set Step += 1
        return Out

    # Reads a player's save and resets progress automatically if a new UTC day has begun.
    GetSyncedSave(Player : player, Today : int)<transacts> : daily_challenge_save =
        Existing := DailyChallengeStorage[Player] or daily_challenge_save{}
        if (Existing.SavedUtcDay <> Today):
            Fresh := daily_challenge_save:
                SavedUtcDay := Today
                ProgressMap := map{}
                CopyDailyChallengeSave<constructor>(Existing)
            if (Player.IsActive[], set DailyChallengeStorage[Player] = Fresh) {}
            return Fresh
        return Existing

    # Call this from your gameplay code whenever a player completes an activity!
    # Returns total reward tickets earned from any challenges completed by this update.
    RecordChallengeProgress<public>(Player : player, ActivityId : string, Amount : int) : int =
        Today := CurrentUtcDay()
        var Save : daily_challenge_save = GetSyncedSave(Player, Today)
        var TicketsEarned : int = 0

        for (Index -> Challenge : GetTodaysChallenges(Today), Challenge.ActivityId = ActivityId):
            ClaimedKey := "c{Index}"
            ProgressKey := "p{Index}"

            if ((Save.ProgressMap[ClaimedKey] or 0) <> 1):
                PrevProgress := Save.ProgressMap[ProgressKey] or 0
                NewProgress :=
                    if (Challenge.Kind = "best"):
                        Max(PrevProgress, Amount)
                    else:
                        PrevProgress + Amount
                var UpdatedMap : [string]int = ConcatenateMaps(Save.ProgressMap, map{ProgressKey => NewProgress})

                if (NewProgress >= Challenge.Target):
                    set UpdatedMap = ConcatenateMaps(UpdatedMap, map{ClaimedKey => 1})
                    set TicketsEarned += Challenge.RewardTickets

                set Save = daily_challenge_save:
                    ProgressMap := UpdatedMap
                    TotalTicketsEarned := Save.TotalTicketsEarned + TicketsEarned
                    CopyDailyChallengeSave<constructor>(Save)

        if (Player.IsActive[], set DailyChallengeStorage[Player] = Save) {}
        return TicketsEarned

    # Builds a readable summary string for HUD / Debug display.
    FormatDailyStatus<public>(Player : player) : string =
        Today := CurrentUtcDay()
        Save := GetSyncedSave(Player, Today)
        var Summary : string = "=== Daily Challenges (UTC Day {Today}) ==="
        for (Index -> Challenge : GetTodaysChallenges(Today)):
            Prog := Save.ProgressMap["p{Index}"] or 0
            Status :=
                if ((Save.ProgressMap["c{Index}"] or 0) = 1):
                    "DONE"
                else:
                    "{Prog}/{Challenge.Target}"
            set Summary = "{Summary}\n- {Challenge.Label}: {Status} (+{Challenge.RewardTickets} tickets)"
        return Summary
