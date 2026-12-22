using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /Verse.org/Verse }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# DETERMINISTIC LEADERBOARD SORTER & BILLBOARD UPDATER
# ============================================================================
# Deterministic top-N sorter for `[player]int` and `[player]float` score maps.
# Handles ties cleanly (stable merge sort + optional tie-breaker map + standard
# competition ranking 1, 1, 3), filters out disconnected/inactive players via
# `Player.IsActive[]`, handles empty maps safely, and optionally formats and
# pushes results to single-billboard or per-row Billboard Devices.
#
# UEFN Setup:
#   Option A (Pure Functions — No Device Required):
#     Drop this file in your project and call:
#       Top := SortIntLeaderboard(Scores, ?TopN := 5)
#       UpdateIntLeaderboardBillboard(MyBillboard, Top, ?Header := "TOP SCORES")
#
#   Option B (Drop-In Device):
#     1. Place `leaderboard_sorter_device` in your island.
#     2. Assign `OptionalSummaryBillboard` (single multi-line board) and/or
#        `RowBillboards` (one billboard per rank slot) in the Details panel.
#     3. Call `LeaderboardDevice.SortAndDisplayInt(Scores)` or
#        `LeaderboardDevice.SortAndDisplayFloat(Scores)` from your game device.
#        Join order is tracked automatically to break exact ties deterministically.
# ============================================================================

leaderboard_sort_direction<public> := enum:
    Descending
    Ascending

leaderboard_int_entry<public> := struct:
    Player<public> : player
    Score<public> : int
    Rank<public> : int
    IsTied<public> : logic

leaderboard_float_entry<public> := struct:
    Player<public> : player
    Score<public> : float
    Rank<public> : int
    IsTied<public> : logic

leaderboard_int_candidate<internal> := struct:
    Player : player
    Score : int
    HasTieBreak : logic
    TieBreakValue : int

leaderboard_float_candidate<internal> := struct:
    Player : player
    Score : float
    HasTieBreak : logic
    TieBreakValue : int

# ----------------------------------------------------------------------------
# Localized Message Builders (for player names on Billboard Devices)
# ----------------------------------------------------------------------------

LeaderboardPlainMessage<localizes>(Text : string) : message = "{Text}"
LeaderboardRowMessage<localizes>(Prefix : string, TargetPlayer : agent, ScoreText : string) : message = "{Prefix} {TargetPlayer} - {ScoreText}"
LeaderboardJoinLinesMessage<localizes>(First : message, Second : message) : message = "{First}\n{Second}"

# ----------------------------------------------------------------------------
# Internal Comparison & Stable Merge Sort Helpers
# ----------------------------------------------------------------------------

LeaderboardIntComesBefore<internal>(
    Left : leaderboard_int_candidate,
    Right : leaderboard_int_candidate,
    Direction : leaderboard_sort_direction
)<transacts><decides> : void =
    if (Left.Score <> Right.Score):
        case (Direction):
            leaderboard_sort_direction.Descending => Left.Score > Right.Score
            leaderboard_sort_direction.Ascending => Left.Score < Right.Score
    else:
        # Exact score tie: smaller TieBreakValue wins; having a tie-breaker beats not having one.
        # If still equal, fail so merge sort preserves original relative order (strict stability).
        if (Left.HasTieBreak? and Right.HasTieBreak?):
            Left.TieBreakValue < Right.TieBreakValue
        else:
            Left.HasTieBreak? and not Right.HasTieBreak?

LeaderboardFloatScoresTied<internal>(Left : float, Right : float, TieEpsilon : float)<transacts><decides> : void =
    if (TieEpsilon > 0.0):
        Abs(Left - Right) <= TieEpsilon
    else:
        Left = Right

LeaderboardFloatComesBefore<internal>(
    Left : leaderboard_float_candidate,
    Right : leaderboard_float_candidate,
    Direction : leaderboard_sort_direction,
    TieEpsilon : float
)<transacts><decides> : void =
    if (not LeaderboardFloatScoresTied[Left.Score, Right.Score, TieEpsilon]):
        case (Direction):
            leaderboard_sort_direction.Descending => Left.Score > Right.Score
            leaderboard_sort_direction.Ascending => Left.Score < Right.Score
    else:
        if (Left.HasTieBreak? and Right.HasTieBreak?):
            Left.TieBreakValue < Right.TieBreakValue
        else:
            Left.HasTieBreak? and not Right.HasTieBreak?

LeaderboardMergeInt<internal>(
    Left : []leaderboard_int_candidate,
    Right : []leaderboard_int_candidate,
    Direction : leaderboard_sort_direction
)<transacts> : []leaderboard_int_candidate =
    var Result : []leaderboard_int_candidate = array{}
    var LeftIndex : int = 0
    var RightIndex : int = 0

    loop:
        if (LeftIndex >= Left.Length or RightIndex >= Right.Length):
            break

        if (LeftItem := Left[LeftIndex], RightItem := Right[RightIndex]):
            if (LeaderboardIntComesBefore[RightItem, LeftItem, Direction]):
                set Result += array{RightItem}
                set RightIndex += 1
            else:
                set Result += array{LeftItem}
                set LeftIndex += 1
        else:
            break

    loop:
        if (LeftIndex >= Left.Length):
            break
        if (LeftItem := Left[LeftIndex]):
            set Result += array{LeftItem}
        set LeftIndex += 1

    loop:
        if (RightIndex >= Right.Length):
            break
        if (RightItem := Right[RightIndex]):
            set Result += array{RightItem}
        set RightIndex += 1

    return Result

LeaderboardMergeSortInt<internal>(
    Items : []leaderboard_int_candidate,
    Direction : leaderboard_sort_direction
)<transacts> : []leaderboard_int_candidate =
    if (Items.Length <= 1):
        return Items

    Mid := Quotient[Items.Length, 2] or 1
    var LeftSlice : []leaderboard_int_candidate = array{}
    var RightSlice : []leaderboard_int_candidate = array{}

    for (Index -> Item : Items):
        if (Index < Mid):
            set LeftSlice += array{Item}
        else:
            set RightSlice += array{Item}

    SortedLeft := LeaderboardMergeSortInt(LeftSlice, Direction)
    SortedRight := LeaderboardMergeSortInt(RightSlice, Direction)
    return LeaderboardMergeInt(SortedLeft, SortedRight, Direction)

LeaderboardMergeFloat<internal>(
    Left : []leaderboard_float_candidate,
    Right : []leaderboard_float_candidate,
    Direction : leaderboard_sort_direction,
    TieEpsilon : float
)<transacts> : []leaderboard_float_candidate =
    var Result : []leaderboard_float_candidate = array{}
    var LeftIndex : int = 0
    var RightIndex : int = 0

    loop:
        if (LeftIndex >= Left.Length or RightIndex >= Right.Length):
            break

        if (LeftItem := Left[LeftIndex], RightItem := Right[RightIndex]):
            if (LeaderboardFloatComesBefore[RightItem, LeftItem, Direction, TieEpsilon]):
                set Result += array{RightItem}
                set RightIndex += 1
            else:
                set Result += array{LeftItem}
                set LeftIndex += 1
        else:
            break

    loop:
        if (LeftIndex >= Left.Length):
            break
        if (LeftItem := Left[LeftIndex]):
            set Result += array{LeftItem}
        set LeftIndex += 1

    loop:
        if (RightIndex >= Right.Length):
            break
        if (RightItem := Right[RightIndex]):
            set Result += array{RightItem}
        set RightIndex += 1

    return Result

LeaderboardMergeSortFloat<internal>(
    Items : []leaderboard_float_candidate,
    Direction : leaderboard_sort_direction,
    TieEpsilon : float
)<transacts> : []leaderboard_float_candidate =
    if (Items.Length <= 1):
        return Items

    Mid := Quotient[Items.Length, 2] or 1
    var LeftSlice : []leaderboard_float_candidate = array{}
    var RightSlice : []leaderboard_float_candidate = array{}

    for (Index -> Item : Items):
        if (Index < Mid):
            set LeftSlice += array{Item}
        else:
            set RightSlice += array{Item}

    SortedLeft := LeaderboardMergeSortFloat(LeftSlice, Direction, TieEpsilon)
    SortedRight := LeaderboardMergeSortFloat(RightSlice, Direction, TieEpsilon)
    return LeaderboardMergeFloat(SortedLeft, SortedRight, Direction, TieEpsilon)

# ----------------------------------------------------------------------------
# Public Sorting & Lookup API
# ----------------------------------------------------------------------------

# Sorts a `[player]int` score map deterministically.
# - `TopN`: max entries to return (`<= 0` returns all entries).
# - `Direction`: `Descending` (default, highest wins) or `Ascending` (lowest wins).
# - `ActiveOnly`: skips disconnected players (`Player.IsActive[]`) when `true`.
# - `TieBreakOrder`: optional `[player]int` map where smaller values win exact ties
#   (e.g., player join order or first-to-reach-score sequence number).
SortIntLeaderboard<public>(
    Scores : [player]int,
    ?TopN : int = 0,
    ?Direction : leaderboard_sort_direction = leaderboard_sort_direction.Descending,
    ?ActiveOnly : logic = true,
    ?TieBreakOrder : [player]int = map{}
)<transacts> : []leaderboard_int_entry =
    var Candidates : []leaderboard_int_candidate = array{}

    for (Player -> Score : Scores):
        Include :=
            if (ActiveOnly?):
                if (Player.IsActive[]):
                    true
                else:
                    false
            else:
                true

        if (Include?):
            Candidate :=
                if (TieValue := TieBreakOrder[Player]):
                    leaderboard_int_candidate:
                        Player := Player
                        Score := Score
                        HasTieBreak := true
                        TieBreakValue := TieValue
                else:
                    leaderboard_int_candidate:
                        Player := Player
                        Score := Score
                        HasTieBreak := false
                        TieBreakValue := 0
            set Candidates += array{Candidate}

    if (Candidates.Length = 0):
        return array{}

    Sorted := LeaderboardMergeSortInt(Candidates, Direction)
    var Entries : []leaderboard_int_entry = array{}
    var CurrentRank : int = 1

    for (Index -> Item : Sorted):
        if (Index > 0, Prev := Sorted[Index - 1]):
            if (Prev.Score <> Item.Score):
                set CurrentRank = Index + 1

        TiedPrev :=
            if (Index > 0, Prev := Sorted[Index - 1], Prev.Score = Item.Score):
                true
            else:
                false
        TiedNext :=
            if (Next := Sorted[Index + 1], Next.Score = Item.Score):
                true
            else:
                false
        IsTied := if (TiedPrev? or TiedNext?) then true else false

        Entry := leaderboard_int_entry:
            Player := Item.Player
            Score := Item.Score
            Rank := CurrentRank
            IsTied := IsTied

        if (TopN <= 0 or Entries.Length < TopN):
            set Entries += array{Entry}

    return Entries

# Sorts a `[player]float` score map deterministically.
# Filters out NaN and +/-Inf values automatically. Use `TieEpsilon > 0.0` to treat
# near-equal float scores (e.g. race timers) as ties.
SortFloatLeaderboard<public>(
    Scores : [player]float,
    ?TopN : int = 0,
    ?Direction : leaderboard_sort_direction = leaderboard_sort_direction.Descending,
    ?ActiveOnly : logic = true,
    ?TieBreakOrder : [player]int = map{},
    ?TieEpsilon : float = 0.0
)<transacts> : []leaderboard_float_entry =
    SafeEpsilon := if (TieEpsilon > 0.0) then TieEpsilon else 0.0
    var Candidates : []leaderboard_float_candidate = array{}

    for (Player -> Score : Scores):
        # Skip non-finite (NaN / +Inf / -Inf) scores safely.
        if (Score.IsFinite[]):
            Include :=
                if (ActiveOnly?):
                    if (Player.IsActive[]):
                        true
                    else:
                        false
                else:
                    true

            if (Include?):
                Candidate :=
                    if (TieValue := TieBreakOrder[Player]):
                        leaderboard_float_candidate:
                            Player := Player
                            Score := Score
                            HasTieBreak := true
                            TieBreakValue := TieValue
                    else:
                        leaderboard_float_candidate:
                            Player := Player
                            Score := Score
                            HasTieBreak := false
                            TieBreakValue := 0
                set Candidates += array{Candidate}

    if (Candidates.Length = 0):
        return array{}

    Sorted := LeaderboardMergeSortFloat(Candidates, Direction, SafeEpsilon)
    var Entries : []leaderboard_float_entry = array{}
    var CurrentRank : int = 1

    for (Index -> Item : Sorted):
        if (Index > 0, Prev := Sorted[Index - 1]):
            if (not LeaderboardFloatScoresTied[Prev.Score, Item.Score, SafeEpsilon]):
                set CurrentRank = Index + 1

        TiedPrev :=
            if (Index > 0, Prev := Sorted[Index - 1], LeaderboardFloatScoresTied[Prev.Score, Item.Score, SafeEpsilon]):
                true
            else:
                false
        TiedNext :=
            if (Next := Sorted[Index + 1], LeaderboardFloatScoresTied[Next.Score, Item.Score, SafeEpsilon]):
                true
            else:
                false
        IsTied := if (TiedPrev? or TiedNext?) then true else false

        Entry := leaderboard_float_entry:
            Player := Item.Player
            Score := Item.Score
            Rank := CurrentRank
            IsTied := IsTied

        if (TopN <= 0 or Entries.Length < TopN):
            set Entries += array{Entry}

    return Entries

FindPlayerIntRank<public>(Entries : []leaderboard_int_entry, Target : player)<transacts><decides> : leaderboard_int_entry =
    var Found : ?leaderboard_int_entry = false
    for (Entry : Entries, not Found?):
        if (Entry.Player = Target):
            set Found = option{Entry}
    Found?

FindPlayerFloatRank<public>(Entries : []leaderboard_float_entry, Target : player)<transacts><decides> : leaderboard_float_entry =
    var Found : ?leaderboard_float_entry = false
    for (Entry : Entries, not Found?):
        if (Entry.Player = Target):
            set Found = option{Entry}
    Found?

# ----------------------------------------------------------------------------
# Formatting & Billboard Device Update Helpers
# ----------------------------------------------------------------------------

LeaderboardFormatFloat<internal>(Value : float, DecimalPlaces : int)<transacts> : string =
    ClampedDecimals :=
        if (DecimalPlaces < 0):
            0
        else if (DecimalPlaces > 4):
            4
        else:
            DecimalPlaces

    var Sign : string = ""
    var Magnitude : float = Value
    if (Value < 0.0):
        set Sign = "-"
        set Magnitude = -Value

    if (ClampedDecimals = 0):
        Whole := Round[Magnitude] or 0
        if (Whole = 0):
            return "0"
        return "{Sign}{Whole}"

    var Scale : int = 1
    for (Step := 1..ClampedDecimals):
        set Scale *= 10

    ScaledInt := Round[Magnitude * (Scale * 1.0)] or 0
    if (ScaledInt = 0):
        var ZeroFrac : string = ""
        for (Step := 1..ClampedDecimals):
            set ZeroFrac += "0"
        return "0.{ZeroFrac}"

    WholePart := Quotient[ScaledInt, Scale] or 0
    FracPart := Mod[ScaledInt, Scale] or 0
    var FracText : string = "{FracPart}"
    loop:
        if (FracText.Length >= ClampedDecimals):
            break
        set FracText = "0{FracText}"

    return "{Sign}{WholePart}.{FracText}"

LeaderboardRankPrefix<internal>(Rank : int, IsTied : logic)<transacts> : string =
    if (IsTied?):
        "#{Rank}="
    else:
        "#{Rank}"

FormatIntLeaderboardMessage<public>(
    Entries : []leaderboard_int_entry,
    ?Header : string = "",
    ?EmptyText : string = "No players yet",
    ?ScoreSuffix : string = ""
) : message =
    if (Entries.Length = 0):
        if (Header.Length > 0):
            return LeaderboardJoinLinesMessage(LeaderboardPlainMessage(Header), LeaderboardPlainMessage(EmptyText))
        return LeaderboardPlainMessage(EmptyText)

    var Body : ?message = false
    if (Header.Length > 0):
        HeaderMsg := LeaderboardPlainMessage(Header)
        set Body = option{HeaderMsg}

    for (Entry : Entries):
        Prefix := LeaderboardRankPrefix(Entry.Rank, Entry.IsTied)
        ScoreText := "{Entry.Score}{ScoreSuffix}"
        RowMsg := LeaderboardRowMessage(Prefix, Entry.Player, ScoreText)
        if (Existing := Body?):
            JoinedMsg := LeaderboardJoinLinesMessage(Existing, RowMsg)
            set Body = option{JoinedMsg}
        else:
            set Body = option{RowMsg}

    if (FinalMsg := Body?):
        return FinalMsg
    return LeaderboardPlainMessage(EmptyText)

FormatFloatLeaderboardMessage<public>(
    Entries : []leaderboard_float_entry,
    ?Header : string = "",
    ?EmptyText : string = "No players yet",
    ?ScoreSuffix : string = "",
    ?DecimalPlaces : int = 1
) : message =
    if (Entries.Length = 0):
        if (Header.Length > 0):
            return LeaderboardJoinLinesMessage(LeaderboardPlainMessage(Header), LeaderboardPlainMessage(EmptyText))
        return LeaderboardPlainMessage(EmptyText)

    var Body : ?message = false
    if (Header.Length > 0):
        HeaderMsg := LeaderboardPlainMessage(Header)
        set Body = option{HeaderMsg}

    for (Entry : Entries):
        Prefix := LeaderboardRankPrefix(Entry.Rank, Entry.IsTied)
        ScoreText := "{LeaderboardFormatFloat(Entry.Score, DecimalPlaces)}{ScoreSuffix}"
        RowMsg := LeaderboardRowMessage(Prefix, Entry.Player, ScoreText)
        if (Existing := Body?):
            JoinedMsg := LeaderboardJoinLinesMessage(Existing, RowMsg)
            set Body = option{JoinedMsg}
        else:
            set Body = option{RowMsg}

    if (FinalMsg := Body?):
        return FinalMsg
    return LeaderboardPlainMessage(EmptyText)

UpdateIntLeaderboardBillboard<public>(
    Billboard : billboard_device,
    Entries : []leaderboard_int_entry,
    ?Header : string = "",
    ?EmptyText : string = "No players yet",
    ?ScoreSuffix : string = ""
) : void =
    Msg := FormatIntLeaderboardMessage(
        Entries,
        ?Header := Header,
        ?EmptyText := EmptyText,
        ?ScoreSuffix := ScoreSuffix
    )
    Billboard.SetText(Msg)
    Billboard.UpdateDisplay()

UpdateFloatLeaderboardBillboard<public>(
    Billboard : billboard_device,
    Entries : []leaderboard_float_entry,
    ?Header : string = "",
    ?EmptyText : string = "No players yet",
    ?ScoreSuffix : string = "",
    ?DecimalPlaces : int = 1
) : void =
    Msg := FormatFloatLeaderboardMessage(
        Entries,
        ?Header := Header,
        ?EmptyText := EmptyText,
        ?ScoreSuffix := ScoreSuffix,
        ?DecimalPlaces := DecimalPlaces
    )
    Billboard.SetText(Msg)
    Billboard.UpdateDisplay()

UpdateIntLeaderboardRowBillboards<public>(
    Billboards : []billboard_device,
    Entries : []leaderboard_int_entry,
    ?EmptySlotText : string = "---",
    ?ScoreSuffix : string = ""
) : void =
    for (Index -> Board : Billboards):
        if (Entry := Entries[Index]):
            Prefix := LeaderboardRankPrefix(Entry.Rank, Entry.IsTied)
            ScoreText := "{Entry.Score}{ScoreSuffix}"
            Board.SetText(LeaderboardRowMessage(Prefix, Entry.Player, ScoreText))
        else:
            SlotNumber := Index + 1
            Board.SetText(LeaderboardPlainMessage("#{SlotNumber} {EmptySlotText}"))
        Board.UpdateDisplay()

UpdateFloatLeaderboardRowBillboards<public>(
    Billboards : []billboard_device,
    Entries : []leaderboard_float_entry,
    ?EmptySlotText : string = "---",
    ?ScoreSuffix : string = "",
    ?DecimalPlaces : int = 1
) : void =
    for (Index -> Board : Billboards):
        if (Entry := Entries[Index]):
            Prefix := LeaderboardRankPrefix(Entry.Rank, Entry.IsTied)
            ScoreText := "{LeaderboardFormatFloat(Entry.Score, DecimalPlaces)}{ScoreSuffix}"
            Board.SetText(LeaderboardRowMessage(Prefix, Entry.Player, ScoreText))
        else:
            SlotNumber := Index + 1
            Board.SetText(LeaderboardPlainMessage("#{SlotNumber} {EmptySlotText}"))
        Board.UpdateDisplay()

# ----------------------------------------------------------------------------
# Drop-In Creative Device Wrapper (Optional)
# ----------------------------------------------------------------------------

leaderboard_sorter_device<public> := class(creative_device):

    @editable
    TopN : int = 5

    @editable
    SortDirection : leaderboard_sort_direction = leaderboard_sort_direction.Descending

    @editable
    FilterInactivePlayers : logic = true

    @editable
    TrackJoinOrderForTies : logic = true

    @editable
    HeaderText : string = "TOP PLAYERS"

    @editable
    EmptyText : string = "No players yet"

    @editable
    EmptySlotText : string = "---"

    @editable
    ScoreSuffix : string = ""

    @editable
    OptionalSummaryBillboard : ?billboard_device = false

    @editable
    RowBillboards : []billboard_device = array{}

    @editable
    DebugLog : logic = false

    var JoinOrderMap<private> : [player]int = map{}
    var NextJoinOrder<private> : int = 1
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        Playspace := GetPlayspace()
        set Subscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(OnPlayerAdded),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

        for (ExistingPlayer : Playspace.GetPlayers()):
            RegisterJoinOrder(ExistingPlayer)

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        set JoinOrderMap = map{}

    OnPlayerAdded(AddedPlayer : player) : void =
        RegisterJoinOrder(AddedPlayer)

    OnPlayerRemoved(RemovedPlayer : player) : void =
        var Cleaned : [player]int = map{}
        for (Key -> Order : JoinOrderMap, Key <> RemovedPlayer):
            if (set Cleaned[Key] = Order) {}
        set JoinOrderMap = Cleaned

    RegisterJoinOrder(TargetPlayer : player) : void =
        if (not JoinOrderMap[TargetPlayer]):
            if (set JoinOrderMap[TargetPlayer] = NextJoinOrder) {}
            set NextJoinOrder += 1

    GetJoinOrderMap<public>()<transacts> : [player]int =
        return JoinOrderMap

    SortAndDisplayInt<public>(Scores : [player]int) : []leaderboard_int_entry =
        TieOrder := if (TrackJoinOrderForTies?) then JoinOrderMap else map{}
        Entries := SortIntLeaderboard(
            Scores,
            ?TopN := TopN,
            ?Direction := SortDirection,
            ?ActiveOnly := FilterInactivePlayers,
            ?TieBreakOrder := TieOrder
        )

        if (SummaryBoard := OptionalSummaryBillboard?):
            UpdateIntLeaderboardBillboard(
                SummaryBoard,
                Entries,
                ?Header := HeaderText,
                ?EmptyText := EmptyText,
                ?ScoreSuffix := ScoreSuffix
            )

        if (RowBillboards.Length > 0):
            UpdateIntLeaderboardRowBillboards(
                RowBillboards,
                Entries,
                ?EmptySlotText := EmptySlotText,
                ?ScoreSuffix := ScoreSuffix
            )

        if (DebugLog?):
            Print("leaderboard_sorter_device: updated {Entries.Length} int entries.")

        return Entries

    SortAndDisplayFloat<public>(
        Scores : [player]float,
        ?DecimalPlaces : int = 1,
        ?TieEpsilon : float = 0.0
    ) : []leaderboard_float_entry =
        TieOrder := if (TrackJoinOrderForTies?) then JoinOrderMap else map{}
        Entries := SortFloatLeaderboard(
            Scores,
            ?TopN := TopN,
            ?Direction := SortDirection,
            ?ActiveOnly := FilterInactivePlayers,
            ?TieBreakOrder := TieOrder,
            ?TieEpsilon := TieEpsilon
        )

        if (SummaryBoard := OptionalSummaryBillboard?):
            UpdateFloatLeaderboardBillboard(
                SummaryBoard,
                Entries,
                ?Header := HeaderText,
                ?EmptyText := EmptyText,
                ?ScoreSuffix := ScoreSuffix,
                ?DecimalPlaces := DecimalPlaces
            )

        if (RowBillboards.Length > 0):
            UpdateFloatLeaderboardRowBillboards(
                RowBillboards,
                Entries,
                ?EmptySlotText := EmptySlotText,
                ?ScoreSuffix := ScoreSuffix,
                ?DecimalPlaces := DecimalPlaces
            )

        if (DebugLog?):
            Print("leaderboard_sorter_device: updated {Entries.Length} float entries.")

        return Entries
