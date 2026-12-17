using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PERSISTENT DAILY CHALLENGES (UTC ROTATION)
# ============================================================================
# Deterministic daily quest rotation (every player gets the same challenges on
# a given UTC day) backed by Verse Persistence. Supports cumulative ("total")
# and single-run high-score ("best") challenge types.
#
# UEFN Setup:
#   1. Place this device in your island.
#   2. Optional: wire `OptionalTestProgressButton` and `OptionalShowStatusButton` to test.
#   3. From your gameplay code, call:
#        Earned := DailyChallengesDevice.RecordChallengeProgress(Player, "elims", 1)
# ============================================================================

daily_challenge_def<public> := struct:
    ActivityId<public> : string
    Kind<public> : string
    Target<public> : int
    RewardTickets<public> : int
    Label<public> : string

daily_challenge_save := class<final><persistable>:
    SavedUtcDay : int = -1
    # Stores "p0".."pN" for progress and "c0".."cN" (1 = claimed).
    ProgressMap : [string]int = map{}
    TotalTicketsEarned : int = 0

CopyDailyChallengeSave<constructor>(Old : daily_challenge_save)<transacts> := daily_challenge_save:
    SavedUtcDay := Old.SavedUtcDay
    ProgressMap := Old.ProgressMap
    TotalTicketsEarned := Old.TotalTicketsEarned

var DailyChallengeStorage : weak_map(player, daily_challenge_save) = map{}

daily_challenges_device<public> := class(creative_device):

    @editable
    OptionalTestProgressButton : ?button_device = false

    @editable
    OptionalShowStatusButton : ?button_device = false

    @editable
    DailyChallengeCount : int = 3

    @editable
    DebugLog : logic = false

    ChallengePool : []daily_challenge_def = array:
        daily_challenge_def{ActivityId := "match", Kind := "total", Target := 3, RewardTickets := 15, Label := "Play 3 matches"}
        daily_challenge_def{ActivityId := "match", Kind := "best", Target := 500, RewardTickets := 20, Label := "Score 500 in one match"}
        daily_challenge_def{ActivityId := "elims", Kind := "total", Target := 10, RewardTickets := 25, Label := "Get 10 eliminations"}
        daily_challenge_def{ActivityId := "coins", Kind := "total", Target := 250, RewardTickets := 15, Label := "Collect 250 coins"}
        daily_challenge_def{ActivityId := "coins", Kind := "best", Target := 100, RewardTickets := 20, Label := "Collect 100 coins in one run"}

    OnBegin<override>()<suspends> : void =
        if (Btn := OptionalTestProgressButton?):
            Btn.InteractedWithEvent.Subscribe(OnTestProgress)
        if (Btn := OptionalShowStatusButton?):
            Btn.InteractedWithEvent.Subscribe(OnShowStatus)

    OnTestProgress(Agent : agent) : void =
        if (Player := player[Agent]):
            Earned := RecordChallengeProgress(Player, "match", 1)
            if (DebugLog?):
                if (Earned > 0):
                    Print("[daily_challenges] Challenge complete! +{Earned} tickets")
                else:
                    Print("[daily_challenges] Recorded +1 match progress")

    OnShowStatus(Agent : agent) : void =
        if (Player := player[Agent]):
            Print(FormatDailyStatus(Player))

    CurrentUtcDay()<reads> : int =
        Floor[GetSecondsSinceEpoch() / 86400.0] or 0

    GetTodaysChallenges<public>(Day : int)<transacts> : []daily_challenge_def =
        var Out : []daily_challenge_def = array{}
        var UsedIndices : []int = array{}
        var Step : int = 0
        TargetCount := Max(1, DailyChallengeCount)
        loop:
            if (Out.Length >= TargetCount or Out.Length >= ChallengePool.Length or Step > 64):
                break
            Raw := Day * 7 + Step * 13
            Idx := Mod[Abs(Raw), ChallengePool.Length] or 0
            var AlreadyUsed : logic = false
            for (U : UsedIndices, U = Idx):
                set AlreadyUsed = true
            if (not AlreadyUsed?, Def := ChallengePool[Idx]):
                set Out += array{Def}
                set UsedIndices += array{Idx}
            set Step += 1
        return Out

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

    # Records progress for ActivityId and returns total newly-earned tickets (never double-counts).
    RecordChallengeProgress<public>(Player : player, ActivityId : string, Amount : int) : int =
        if (Amount <= 0):
            return 0
        Today := CurrentUtcDay()
        Save := GetSyncedSave(Player, Today)
        var UpdatedMap : [string]int = Save.ProgressMap
        var TicketsEarnedThisCall : int = 0

        for (Index -> Challenge : GetTodaysChallenges(Today), Challenge.ActivityId = ActivityId):
            ClaimedKey := "c{Index}"
            ProgressKey := "p{Index}"
            if ((UpdatedMap[ClaimedKey] or 0) <> 1):
                PrevProgress := UpdatedMap[ProgressKey] or 0
                NewProgress :=
                    if (Challenge.Kind = "best"):
                        Max(PrevProgress, Amount)
                    else:
                        PrevProgress + Amount
                set UpdatedMap = ConcatenateMaps(UpdatedMap, map{ProgressKey => NewProgress})

                if (NewProgress >= Challenge.Target):
                    set UpdatedMap = ConcatenateMaps(UpdatedMap, map{ClaimedKey => 1})
                    set TicketsEarnedThisCall += Challenge.RewardTickets

        FinalSave := daily_challenge_save:
            ProgressMap := UpdatedMap
            TotalTicketsEarned := Save.TotalTicketsEarned + TicketsEarnedThisCall
            CopyDailyChallengeSave<constructor>(Save)

        if (Player.IsActive[], set DailyChallengeStorage[Player] = FinalSave) {}
        return TicketsEarnedThisCall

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
