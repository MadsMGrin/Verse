using { /Fortnite.com/Devices }
using { /Verse.org/Random }
using { /Verse.org/Simulation }
using { /Verse.org/Verse }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# TEAM BALANCER (N-TEAM JOIN-IN-PROGRESS & DISCONNECT BALANCER)
# ============================================================================
# Keeps N teams balanced across initial lobby players, join-in-progress
# arrivals, and mid-match disconnects using an `@editable` array of
# `class_and_team_selector_device`. Tracks per-team membership and counts
# accurately as players join, switch, or leave, with optional auto-rebalance
# on disconnect and zero-code Trigger hooks for manual rebalance/shuffle.
#
# UEFN Setup:
#   1. Place one Class and Team Selector Device per team (2 or more).
#      On each device, set "Team to Switch To" to that team (Team 1, Team 2,
#      etc.) and optionally set "Class to Switch To" if using team classes.
#   2. Place `team_balancer_device` in your island and add all Class and Team
#      Selector Devices into the `TeamSelectors` array.
#   3. In Island Settings, set Teams to Custom (or Split Evenly) and Join in
#      Progress to Spawn so new players enter the match normally.
#   4. Optional:
#      - Enable `SwitchClassWithTeam` if each team selector also grants a class.
#      - Enable `AutoRebalanceOnDisconnect` to automatically move a player when
#        a disconnect makes team sizes differ by more than `MaxTeamSizeImbalance`.
#      - Assign `OptionalRebalanceTrigger` or `OptionalShuffleAllTrigger` for
#        zero-code round-start rebalancing or team scrambles.
# ============================================================================

team_balancer_assignment<public> := struct:
    Player<public> : player
    TeamIndex<public> : int
    PreviousTeamIndex<public> : ?int = false

team_balancer_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:team_balancer_assignment) : void}

team_balancer_signal_handle<internal> := class(cancelable):
    Owner<public> : team_balancer_assignment_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

team_balancer_assignment_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []team_balancer_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:team_balancer_assignment) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := team_balancer_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        team_balancer_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : team_balancer_assignment) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []team_balancer_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

team_balancer_device<public> := class(creative_device):

    # One Class and Team Selector Device per team (index 0 = first team, etc.).
    @editable
    TeamSelectors : []class_and_team_selector_device = array{}

    # When true, all players already in the session are assigned balanced teams on OnBegin.
    @editable
    BalanceInitialPlayersOnBegin : logic = true

    # When true, initial players are shuffled before round-robin team assignment.
    @editable
    ShuffleInitialPlayers : logic = true

    # When true, players joining mid-match are automatically placed on the smallest team.
    @editable
    AutoAssignJoinInProgress : logic = true

    # When true, calls ChangeTeamAndClass instead of ChangeTeam on the team selector.
    @editable
    SwitchClassWithTeam : logic = false

    # When true, ties for the smallest team are broken randomly instead of lowest index first.
    @editable
    RandomizeTies : logic = true

    # When true, a mid-match disconnect triggers a rebalance if team counts exceed MaxTeamSizeImbalance.
    @editable
    AutoRebalanceOnDisconnect : logic = false

    # Maximum allowed player-count difference between largest and smallest teams (clamped >= 1).
    @editable
    MaxTeamSizeImbalance : int = 1

    # Optional zero-code Trigger: moves players only if imbalance exceeds MaxTeamSizeImbalance.
    @editable
    OptionalRebalanceTrigger : ?trigger_device = false

    # Optional zero-code Trigger: shuffles and evenly redistributes all active players across all teams.
    @editable
    OptionalShuffleAllTrigger : ?trigger_device = false

    @editable
    DebugLog : logic = false

    # Fires whenever a player is assigned or moved to a team by this balancer.
    OnPlayerAssigned<public> : team_balancer_assignment_signal = team_balancer_assignment_signal{}

    var PlayerTeamIndex<private> : [player]int = map{}
    var PlayerAssignOrder<private> : [player]int = map{}
    var TeamCounts<private> : []int = array{}
    var NextAssignSequence<private> : int = 1
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        RebuildTeamCounts()

        Playspace := GetPlayspace()
        set Subscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(OnPlayerAdded),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

        if (RebalanceTrigger := OptionalRebalanceTrigger?):
            set Subscriptions += array{RebalanceTrigger.TriggeredEvent.Subscribe(OnRebalanceTriggered)}

        if (ShuffleTrigger := OptionalShuffleAllTrigger?):
            set Subscriptions += array{ShuffleTrigger.TriggeredEvent.Subscribe(OnShuffleAllTriggered)}

        if (TeamSelectors.Length = 0):
            if (DebugLog?):
                Print("[team_balancer] Warning: TeamSelectors array is empty. Assign at least 2 selectors.")
            return

        if (BalanceInitialPlayersOnBegin?):
            InitialPlayers := Playspace.GetPlayers()
            OrderedPlayers := if (ShuffleInitialPlayers?) then Shuffle(InitialPlayers) else InitialPlayers
            for (ExistingPlayer : OrderedPlayers):
                if (ExistingPlayer.IsActive[]):
                    AssignPlayerToSmallestTeam(ExistingPlayer)

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        OnPlayerAssigned.Clear()
        set PlayerTeamIndex = map{}
        set PlayerAssignOrder = map{}
        set TeamCounts = array{}

    # Assigns an unassigned player to the smallest team and returns the chosen 0-based team index.
    # If the player is already tracked, returns their current team index without moving them.
    AssignPlayerToSmallestTeam<public>(Player : player) : ?int =
        if (TeamSelectors.Length = 0):
            return false

        if (ExistingTeam := PlayerTeamIndex[Player]):
            return option{ExistingTeam}

        MaybeTarget := PickSmallestTeamIndex()
        if (TargetTeam := MaybeTarget?):
            Assigned := AssignPlayerToTeam(Player, TargetTeam)
            if (Assigned?):
                return option{TargetTeam}
        return false

    # Assigns or moves `Player` to `TeamIndex` (0-based index into `TeamSelectors`).
    # Returns true if the assignment succeeded.
    AssignPlayerToTeam<public>(Player : player, TeamIndex : int) : logic =
        if (TeamIndex < 0 or TeamIndex >= TeamSelectors.Length):
            return false

        if (not Player.IsActive[]):
            return false

        if (Selector := TeamSelectors[TeamIndex]):
            PreviousTeam : ?int = if (Prev := PlayerTeamIndex[Player]) then option{Prev} else false

            if (set PlayerTeamIndex[Player] = TeamIndex) {}
            if (set PlayerAssignOrder[Player] = NextAssignSequence) {}
            set NextAssignSequence += 1
            RebuildTeamCounts()

            if (SwitchClassWithTeam?):
                Selector.ChangeTeamAndClass(Player)
            else:
                Selector.ChangeTeam(Player)

            if (DebugLog?):
                NewCount := GetTeamCount(TeamIndex)
                Print("[team_balancer] Assigned player to team index {TeamIndex} (count now {NewCount}).")

            OnPlayerAssigned.Emit(team_balancer_assignment{
                Player := Player,
                TeamIndex := TeamIndex,
                PreviousTeamIndex := PreviousTeam
            })
            return true

        return false

    # Moves the most-recently-assigned player(s) from the largest team to the smallest team
    # until LargestCount - SmallestCount <= Max(1, MaxTeamSizeImbalance). Returns number moved.
    RebalanceTeams<public>() : int =
        if (TeamSelectors.Length < 2):
            return 0

        PruneInactivePlayers()

        AllowedImbalance := Max(1, MaxTeamSizeImbalance)
        var MovedCount : int = 0
        var GuardIterations : int = 0
        MaxIterations := PlayerTeamIndex.Length

        loop:
            if (GuardIterations >= MaxIterations):
                break
            set GuardIterations += 1

            MaybeSmallest := PickSmallestTeamIndex()
            if (
                LargestIndex := GetLargestTeamIndex[]
                SmallestIndex := MaybeSmallest?
                LargestIndex <> SmallestIndex
            ):
                LargestCount := GetTeamCount(LargestIndex)
                SmallestCount := GetTeamCount(SmallestIndex)
                if (LargestCount - SmallestCount > AllowedImbalance):
                    MaybeCandidate := PickMoveCandidate(LargestIndex)
                    if (Candidate := MaybeCandidate?):
                        Moved := AssignPlayerToTeam(Candidate, SmallestIndex)
                        if (Moved?):
                            set MovedCount += 1
                        else:
                            break
                    else:
                        break
                else:
                    break
            else:
                break

        if (DebugLog?, MovedCount > 0):
            Print("[team_balancer] Rebalanced teams: moved {MovedCount} player(s).")

        return MovedCount

    # Shuffles all active players and redistributes them evenly across all teams.
    ShuffleAndRedistributeAll<public>() : void =
        if (TeamSelectors.Length = 0):
            return

        set PlayerTeamIndex = map{}
        set PlayerAssignOrder = map{}
        RebuildTeamCounts()

        ActivePlayers := GetActiveSessionPlayers()
        Shuffled := Shuffle(ActivePlayers)
        TeamCount := TeamSelectors.Length
        var Cursor : int = 0

        for (Player : Shuffled):
            if (TargetTeam := Mod[Cursor, TeamCount]):
                AssignPlayerToTeam(Player, TargetTeam)
                set Cursor += 1

        if (DebugLog?):
            Print("[team_balancer] Shuffled and redistributed {Cursor} active player(s) across {TeamCount} teams.")

    # Returns the player's currently tracked 0-based team index, or fails if untracked.
    GetPlayerTeamIndex<public>(Player : player)<decides><transacts> : int =
        PlayerTeamIndex[Player]

    # Returns the current tracked player count for `TeamIndex` (0 if out of range).
    GetTeamCount<public>(TeamIndex : int)<transacts> : int =
        if (Count := TeamCounts[TeamIndex]):
            return Count
        return 0

    # Returns a copy of the per-team player counts array aligned with `TeamSelectors`.
    GetTeamCounts<public>()<transacts> : []int =
        TeamCounts

    # Returns all tracked players currently assigned to `TeamIndex`.
    GetTeamPlayers<public>(TeamIndex : int)<transacts> : []player =
        var Result : []player = array{}
        for (TrackedPlayer -> AssignedIndex : PlayerTeamIndex):
            if (AssignedIndex = TeamIndex):
                set Result += array{TrackedPlayer}
        return Result

    # Returns the number of configured teams (`TeamSelectors.Length`).
    GetTeamTotal<public>()<transacts> : int =
        TeamSelectors.Length

    # Returns the lowest-index team currently tied for the smallest player count.
    GetSmallestTeamIndex<public>()<decides><transacts> : int =
        TeamCounts.Length > 0
        var BestIndex : int = 0
        var BestCount : int = TeamCounts[0]
        for (Index := 1..TeamCounts.Length - 1):
            if (Count := TeamCounts[Index], Count < BestCount):
                set BestCount = Count
                set BestIndex = Index
        BestIndex

    # Returns the lowest-index team currently tied for the largest player count.
    GetLargestTeamIndex<public>()<decides><transacts> : int =
        TeamCounts.Length > 0
        var BestIndex : int = 0
        var BestCount : int = TeamCounts[0]
        for (Index := 1..TeamCounts.Length - 1):
            if (Count := TeamCounts[Index], Count > BestCount):
                set BestCount = Count
                set BestIndex = Index
        BestIndex

    # Returns `LargestTeamCount - SmallestTeamCount`, or 0 when fewer than 2 teams exist.
    GetCurrentImbalance<public>()<transacts> : int =
        if (
            TeamCounts.Length >= 2
            LargestIndex := GetLargestTeamIndex[]
            SmallestIndex := GetSmallestTeamIndex[]
            LargestCount := TeamCounts[LargestIndex]
            SmallestCount := TeamCounts[SmallestIndex]
        ):
            return LargestCount - SmallestCount
        return 0

    OnPlayerAdded<private>(JoiningPlayer : player) : void =
        if (not AutoAssignJoinInProgress?):
            return
        if (TeamSelectors.Length = 0):
            return
        if (PlayerTeamIndex[JoiningPlayer]):
            return

        AssignPlayerToSmallestTeam(JoiningPlayer)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        PreviousTeam : ?int = if (OldIndex := PlayerTeamIndex[LeavingPlayer]) then option{OldIndex} else false

        RemoveTrackedPlayer(LeavingPlayer)

        if (DebugLog?):
            if (OldIndex := PreviousTeam?):
                Remaining := GetTeamCount(OldIndex)
                Print("[team_balancer] Player left team index {OldIndex} (count now {Remaining}).")

        if (AutoRebalanceOnDisconnect?):
            RebalanceTeams()

    OnRebalanceTriggered<private>(MaybeAgent : ?agent) : void =
        RebalanceTeams()

    OnShuffleAllTriggered<private>(MaybeAgent : ?agent) : void =
        ShuffleAndRedistributeAll()

    PickSmallestTeamIndex<private>() : ?int =
        if (TeamCounts.Length = 0):
            return false

        var MinCount : int = 0
        if (FirstCount := TeamCounts[0]):
            set MinCount = FirstCount

        for (Index := 1..TeamCounts.Length - 1):
            if (Count := TeamCounts[Index], Count < MinCount):
                set MinCount = Count

        var TiedIndices : []int = array{}
        for (Index := 0..TeamCounts.Length - 1):
            if (Count := TeamCounts[Index], Count = MinCount):
                set TiedIndices += array{Index}

        if (TiedIndices.Length = 0):
            return false

        if (RandomizeTies?, TiedIndices.Length > 1):
            PickSlot := GetRandomInt(0, TiedIndices.Length - 1)
            if (Chosen := TiedIndices[PickSlot]):
                return option{Chosen}

        if (First := TiedIndices[0]):
            return option{First}
        return false

    # Picks the most-recently-assigned active player on `TeamIndex` to minimize disruption when rebalancing.
    PickMoveCandidate<private>(TeamIndex : int)<transacts> : ?player =
        var BestPlayer : ?player = false
        var BestOrder : int = -1

        for (TrackedPlayer -> AssignedIndex : PlayerTeamIndex):
            if (AssignedIndex = TeamIndex, TrackedPlayer.IsActive[]):
                Order := if (Seq := PlayerAssignOrder[TrackedPlayer]) then Seq else 0
                if (Order > BestOrder):
                    set BestOrder = Order
                    set BestPlayer = option{TrackedPlayer}

        return BestPlayer

    GetActiveSessionPlayers<private>()<transacts> : []player =
        var Active : []player = array{}
        for (Player : GetPlayspace().GetPlayers()):
            if (Player.IsActive[]):
                set Active += array{Player}
        return Active

    RemoveTrackedPlayer<private>(TargetPlayer : player)<transacts> : void =
        var UpdatedTeams : [player]int = map{}
        for (Key -> Val : PlayerTeamIndex, Key <> TargetPlayer):
            if (set UpdatedTeams[Key] = Val) {}
        set PlayerTeamIndex = UpdatedTeams

        var UpdatedOrders : [player]int = map{}
        for (Key -> Val : PlayerAssignOrder, Key <> TargetPlayer):
            if (set UpdatedOrders[Key] = Val) {}
        set PlayerAssignOrder = UpdatedOrders

        RebuildTeamCounts()

    PruneInactivePlayers<private>()<transacts> : void =
        var UpdatedTeams : [player]int = map{}
        var UpdatedOrders : [player]int = map{}
        for (TrackedPlayer -> AssignedIndex : PlayerTeamIndex):
            if (TrackedPlayer.IsActive[]):
                if (set UpdatedTeams[TrackedPlayer] = AssignedIndex) {}
                if (Order := PlayerAssignOrder[TrackedPlayer]):
                    if (set UpdatedOrders[TrackedPlayer] = Order) {}
        set PlayerTeamIndex = UpdatedTeams
        set PlayerAssignOrder = UpdatedOrders
        RebuildTeamCounts()

    RebuildTeamCounts<private>()<transacts> : void =
        var Counts : []int = array{}
        for (Index := 0..TeamSelectors.Length - 1):
            set Counts += array{0}

        for (TrackedPlayer -> AssignedIndex : PlayerTeamIndex):
            if (Current := Counts[AssignedIndex]):
                if (set Counts[AssignedIndex] = Current + 1) {}

        set TeamCounts = Counts
