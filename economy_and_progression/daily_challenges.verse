using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PERSISTENT DAILY CHALLENGES (UTC ROTATION)
# ============================================================================
# Deterministic daily quest rotation (every player gets the same challenges on
# a given UTC day, using a seeded Fisher-Yates shuffle that works cleanly for
# any pool size) backed by Verse Persistence. Supports cumulative ("total")
# and single-run high-score ("best") challenge types.
#
# UEFN Setup:
#   1. Place this device in your island.
#   2. Optional: wire `OptionalTestProgressButton` and `OptionalShowStatusButton` to test.
#   3. From your gameplay code, call:
#        Earned := DailyChallengesDevice.RecordChallengeProgress(Player, "elims", 1)
#      or subscribe to `OnChallengeCompleted`.
# ============================================================================

daily_challenge_def<public> := struct:
    ActivityId<public> : string
    Kind<public> : string
    Target<public> : int
    RewardTickets<public> : int
    Label<public> : string

daily_challenge_completed_info<public> := struct:
    Player<public> : player
    Challenge<public> : daily_challenge_def
    TicketsAwarded<public> : int

daily_challenge_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:daily_challenge_completed_info) : void}

daily_challenge_signal_handle<internal> := class(cancelable):
    Owner<public> : daily_challenge_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

daily_challenge_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []daily_challenge_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:daily_challenge_completed_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := daily_challenge_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        daily_challenge_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : daily_challenge_completed_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []daily_challenge_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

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

    # Fired whenever a player completes a daily challenge for the first time that day.
    OnChallengeCompleted<public> : daily_challenge_signal = daily_challenge_signal{}

    ChallengePool : []daily_challenge_def = array:
        daily_challenge_def{ActivityId := "match", Kind := "total", Target := 3, RewardTickets := 15, Label := "Play 3 matches"}
        daily_challenge_def{ActivityId := "match", Kind := "best", Target := 500, RewardTickets := 20, Label := "Score 500 in one match"}
        daily_challenge_def{ActivityId := "elims", Kind := "total", Target := 10, RewardTickets := 25, Label := "Get 10 eliminations"}
        daily_challenge_def{ActivityId := "coins", Kind := "total", Target := 250, RewardTickets := 15, Label := "Collect 250 coins"}
        daily_challenge_def{ActivityId := "coins", Kind := "best", Target := 100, RewardTickets := 20, Label := "Collect 100 coins in one run"}

    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        if (Btn := OptionalTestProgressButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnTestProgress)}
        if (Btn := OptionalShowStatusButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnShowStatus)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        OnChallengeCompleted.Clear()

    OnTestProgress<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            Earned := RecordChallengeProgress(Player, "match", 1)
            if (DebugLog?):
                if (Earned > 0):
                    Print("[daily_challenges] Challenge complete! +{Earned} tickets")
                else:
                    Print("[daily_challenges] Recorded +1 match progress")

    OnShowStatus<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            Print(FormatDailyStatus(Player))

    CurrentUtcDay<private>()<reads> : int =
        Floor[GetSecondsSinceEpoch() / 86400.0] or 0

    GetTodaysChallenges<public>(Day : int)<transacts> : []daily_challenge_def =
        PoolSize := ChallengePool.Length
        if (PoolSize <= 0):
            return array{}

        TargetCount := Min(PoolSize, Max(1, DailyChallengeCount))
        var Indices : []int = array{}
        for (Idx := 0..PoolSize - 1):
            set Indices += array{Idx}

        DayMod := Mod[Abs(Day), 2147483647] or 1
        var Seed : int = Mod[DayMod * 48271 + 12345, 2147483647] or 1
        var Out : []daily_challenge_def = array{}
        for (Slot := 0..TargetCount - 1):
            set Seed = Mod[Seed * 48271 + 12345, 2147483647] or 1
            RemainingCount := PoolSize - Slot
            PickOffset := Mod[Seed, RemainingCount] or 0
            SwapIdx := Slot + PickOffset

            if (PickedPoolIdx := Indices[SwapIdx], SlotPoolIdx := Indices[Slot]):
                if (set Indices[Slot] = PickedPoolIdx) {}
                if (set Indices[SwapIdx] = SlotPoolIdx) {}
                if (Def := ChallengePool[PickedPoolIdx]):
                    set Out += array{Def}
        return Out

    GetSyncedSave<private>(Player : player, Today : int)<transacts> : daily_challenge_save =
        if (not Player.IsActive[]):
            return daily_challenge_save{SavedUtcDay := Today}
        Existing := DailyChallengeStorage[Player] or daily_challenge_save{}
        if (Existing.SavedUtcDay <> Today):
            Fresh := daily_challenge_save:
                SavedUtcDay := Today
                ProgressMap := map{}
                CopyDailyChallengeSave<constructor>(Existing)
            if (set DailyChallengeStorage[Player] = Fresh) {}
            return Fresh
        return Existing

    # Records progress for ActivityId and returns total newly-earned tickets (never double-counts).
    RecordChallengeProgress<public>(Player : player, ActivityId : string, Amount : int) : int =
        if (Amount <= 0 or not Player.IsActive[]):
            return 0
        Today := CurrentUtcDay()
        Save := GetSyncedSave(Player, Today)
        var UpdatedMap : [string]int = Save.ProgressMap
        var TicketsEarnedThisCall : int = 0
        var NewlyCompleted : []daily_challenge_def = array{}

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
                    set NewlyCompleted += array{Challenge}

        FinalSave := daily_challenge_save:
            ProgressMap := UpdatedMap
            TotalTicketsEarned := Save.TotalTicketsEarned + TicketsEarnedThisCall
            CopyDailyChallengeSave<constructor>(Save)

        if (Player.IsActive[], set DailyChallengeStorage[Player] = FinalSave) {}

        for (Done : NewlyCompleted):
            OnChallengeCompleted.Emit(daily_challenge_completed_info{
                Player := Player
                Challenge := Done
                TicketsAwarded := Done.RewardTickets
            })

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
