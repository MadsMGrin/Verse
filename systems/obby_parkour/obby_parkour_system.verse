using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Fortnite.com/FortPlayerUtilities }
using { /Fortnite.com/Game }
using { /Fortnite.com/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Colors }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# OBBY / PARKOUR & SPEEDRUN CHECKPOINT SYSTEM (ANTI-SKIP + PERSISTENT PB)
# ============================================================================
# Complete plug-and-play parkour/obby manager solving every common UEFN gap:
#   - Ordered checkpoint progression with strict anti-skip protection
#   - Instant zero-screen fall-zone & elimination respawn at active checkpoint
#   - Live speedrun timer, persistent Personal Best (PB), and split deltas
#   - Built-in zero-UMG HUD (`Stage 4/12 | 00:42.1 | PB 00:39.8`)
#   - Optional Reset Run / Warp to Checkpoint buttons & leaderboard export map
#
# UEFN Setup (2-minute plug-and-play):
#   1. Place `obby_parkour_system_device` and populate `Checkpoints` in order
#      (index 0 = Start / Spawn pad pre-assigned as Stage 1, index 1+ = checkpoints, last entry = Finish).
#   2. Per checkpoint, assign `OptionalZone` (Mutator Zone) and/or `OptionalTrigger`,
#      plus an optional `OptionalRespawnMarker` prop for spawn orientation.
#   3. Optional: add fall-death Mutator Zones to `FallRespawnZones`, wire
#      `OptionalResetRunButton` / `OptionalReturnToCheckpointButton`, and ship!
# ============================================================================

obby_player_save := class<final><persistable>:
    # Best full-course time in seconds (-1.0 = no completion yet).
    BestTimeSeconds : float = -1.0
    HighestStageReached : int = 0
    Completions : int = 0

CopyObbyPlayerSave<constructor>(Old : obby_player_save)<transacts> := obby_player_save:
    BestTimeSeconds := Old.BestTimeSeconds
    HighestStageReached := Old.HighestStageReached
    Completions := Old.Completions

var ObbyProgressStorage : weak_map(player, obby_player_save) = map{}

obby_checkpoint_entry<public> := class<concrete>:
    # Optional custom stage label (defaults to "Stage N" if blank).
    @editable
    StageName<public> : string = ""

    # Mutator Zone players walk into to claim this checkpoint.
    @editable
    OptionalZone<public> : ?mutator_zone_device = false

    # Trigger Device players step on to claim this checkpoint.
    @editable
    OptionalTrigger<public> : ?trigger_device = false

    # Reference prop for respawn position & rotation (+ `RespawnZOffsetCm`).
    # Falls back to Zone/Trigger transform + `RespawnZOffsetCm` if unset.
    @editable
    OptionalRespawnMarker<public> : ?creative_prop = false

    @editable
    OptionalReachAudio<public> : ?audio_player_device = false

    @editable
    OptionalReachVfx<public> : ?vfx_spawner_device = false

    @editable
    OptionalStageRewardGranter<public> : ?item_granter_device = false

obby_stage_info<public> := struct:
    Player<public> : player
    StageIndex<public> : int
    TotalStages<public> : int
    ElapsedSeconds<public> : float

obby_finish_info<public> := struct:
    Player<public> : player
    RunTimeSeconds<public> : float
    PreviousBestSeconds<public> : float
    IsNewPersonalBest<public> : logic
    TotalCompletions<public> : int

obby_stage_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:obby_stage_info) : void}

obby_stage_signal_handle<internal> := class(cancelable):
    Owner<public> : obby_stage_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

obby_stage_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []obby_stage_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:obby_stage_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := obby_stage_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        obby_stage_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : obby_stage_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []obby_stage_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

obby_finish_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:obby_finish_info) : void}

obby_finish_signal_handle<internal> := class(cancelable):
    Owner<public> : obby_finish_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

obby_finish_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []obby_finish_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:obby_finish_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := obby_finish_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        obby_finish_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : obby_finish_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []obby_finish_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

obby_cp_zone_listener<internal> := class:
    Controller : obby_parkour_system_device
    StageIndex : int

    OnZoneEntered(Agent : agent) : void =
        Controller.HandleCheckpointTouched(Agent, StageIndex)

obby_cp_trigger_listener<internal> := class:
    Controller : obby_parkour_system_device
    StageIndex : int

    OnTriggered(MaybeAgent : ?agent) : void =
        if (Agent := MaybeAgent?):
            Controller.HandleCheckpointTouched(Agent, StageIndex)

obby_player_run_state<internal> := class:
    var CurrentStage : int = 0
    var RunStartTime : float = 0.0
    var FinishedRunTime : float = -1.0
    var IsFinished : logic = false
    var BannerText : string = ""
    var BannerColor : color = NamedColors.Gold
    var BannerExpiresAt : float = 0.0
    var ElimSub : ?cancelable = false

ObbyMessage<localizes>(Text : string) : message = "{Text}"

# Formats seconds as MM:SS.t (tenths of a second) for speedrun timers.
FormatObbyTime<public>(Seconds : float)<transacts> : string =
    Clamped := Max(0.0, Seconds)
    TotalTenths := Floor[Clamped * 10.0 + 0.5] or 0
    Tenths := Mod[TotalTenths, 10] or 0
    TotalWhole := Quotient[TotalTenths, 10] or 0
    Mins := Quotient[TotalWhole, 60] or 0
    Secs := Mod[TotalWhole, 60] or 0
    MinStr := if (Mins < 10) then "0{Mins}" else "{Mins}"
    SecStr := if (Secs < 10) then "0{Secs}" else "{Secs}"
    return "{MinStr}:{SecStr}.{Tenths}"

obby_player_hud<internal> := class:
    RootCanvas : canvas
    MainLabel : text_block
    BannerLabel : text_block

    Update(MainText : string, BannerText : string, BannerColor : color) : void =
        MainLabel.SetText(ObbyMessage(MainText))
        BannerLabel.SetText(ObbyMessage(BannerText))
        BannerLabel.SetTextColor(BannerColor)

obby_parkour_system_device<public> := class(creative_device):

    # Ordered list of checkpoints (index 0 = Start/Stage 1, last index = Finish).
    @editable
    Checkpoints : []obby_checkpoint_entry = array{}

    # Mutator Zones below the course that instantly warp falling players back to their current checkpoint.
    @editable
    FallRespawnZones : []mutator_zone_device = array{}

    # Optional button that resets the interacting player back to Stage 1 with a fresh timer.
    @editable
    OptionalResetRunButton : ?button_device = false

    # Optional button that warps the interacting player back to their active checkpoint.
    @editable
    OptionalReturnToCheckpointButton : ?button_device = false

    @editable
    OptionalFinishGranter : ?item_granter_device = false

    @editable
    OptionalFinishTrigger : ?trigger_device = false

    @editable
    OptionalFinishAudio : ?audio_player_device = false

    # Anti-skip: when true, players can only advance to `CurrentStage + 1` (cannot skip stages).
    @editable
    StrictSequentialOrder : logic = true

    # Instantly respawns eliminated players at their current checkpoint with no respawn screen.
    @editable
    AutoRespawnOnElimination : logic = true

    # Vertical height offset (cm) applied when teleporting/respawning at a checkpoint (set 0.0 for exact marker Z).
    @editable
    RespawnZOffsetCm : float = 180.0

    # Displays a built-in zero-UMG HUD (`Stage 3/10 | 00:24.5 | PB 00:21.2`).
    @editable
    ShowHud : logic = true

    @editable
    DebugLog : logic = false

    OnStageReached<public> : obby_stage_signal = obby_stage_signal{}
    OnCourseCompleted<public> : obby_finish_signal = obby_finish_signal{}

    var RunStates<private> : [player]obby_player_run_state = map{}
    var PlayerHuds<private> : [player]obby_player_hud = map{}
    var Subscriptions<private> : []cancelable = array{}
    var CancelHudLoopEvent<private> : event() = event(){}

    OnBegin<override>()<suspends> : void =
        for (Idx -> Cp : Checkpoints):
            if (Zone := Cp.OptionalZone?):
                ZListener := obby_cp_zone_listener{Controller := Self, StageIndex := Idx}
                set Subscriptions += array{Zone.AgentEntersEvent.Subscribe(ZListener.OnZoneEntered)}
            if (Trig := Cp.OptionalTrigger?):
                TListener := obby_cp_trigger_listener{Controller := Self, StageIndex := Idx}
                set Subscriptions += array{Trig.TriggeredEvent.Subscribe(TListener.OnTriggered)}

        for (FallZone : FallRespawnZones):
            set Subscriptions += array{FallZone.AgentEntersEvent.Subscribe(OnEnteredFallZone)}

        if (ResetBtn := OptionalResetRunButton?):
            set Subscriptions += array{ResetBtn.InteractedWithEvent.Subscribe(OnResetButtonPressed)}
        if (ReturnBtn := OptionalReturnToCheckpointButton?):
            set Subscriptions += array{ReturnBtn.InteractedWithEvent.Subscribe(OnReturnButtonPressed)}

        Playspace := GetPlayspace()
        set Subscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(OnPlayerAdded),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

        for (Player : Playspace.GetPlayers()):
            InitPlayer(Player)

        if (ShowHud?):
            spawn { RunHudLoop() }

    OnEnd<override>() : void =
        CancelHudLoopEvent.Signal()
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        for (Player -> State : RunStates):
            if (ESub := State.ElimSub?):
                ESub.Cancel()
        for (Player -> Hud : PlayerHuds):
            if (Player.IsActive[], PlayerUI := GetPlayerUI[Player]):
                PlayerUI.RemoveWidget(Hud.RootCanvas)
        set RunStates = map{}
        set PlayerHuds = map{}
        OnStageReached.Clear()
        OnCourseCompleted.Clear()

    # Returns the player's current 0-based stage index.
    GetPlayerStage<public>(Player : player)<transacts> : int =
        if (State := RunStates[Player]):
            return State.CurrentStage
        return 0

    # Returns the player's current run time in seconds (frozen at finish time once completed).
    GetRunElapsedSeconds<public>(Player : player)<transacts> : float =
        if (State := RunStates[Player]):
            if (State.IsFinished?, State.FinishedRunTime >= 0.0):
                return State.FinishedRunTime
            return Max(0.0, GetSimulationElapsedTime() - State.RunStartTime)
        return 0.0

    # Returns persisted Personal Best in seconds, or -1.0 if never completed.
    GetPersonalBestSeconds<public>(Player : player)<transacts> : float =
        if (Player.IsActive[], Save := ObbyProgressStorage[Player]):
            return Save.BestTimeSeconds
        return -1.0

    # Returns persisted completion count for `Player`.
    GetCompletions<public>(Player : player)<transacts> : int =
        if (Player.IsActive[], Save := ObbyProgressStorage[Player]):
            return Save.Completions
        return 0

    # Exports active players' Personal Bests as `[player]float` (plugs directly into `leaderboard_sorter`).
    GetAllPersonalBests<public>()<transacts> : [player]float =
        var Out : [player]float = map{}
        for (Player : GetPlayspace().GetPlayers()):
            if (Player.IsActive[], Save := ObbyProgressStorage[Player], Save.BestTimeSeconds >= 0.0):
                if (set Out[Player] = Save.BestTimeSeconds) {}
        return Out

    # Attempts to advance `Player` to `TargetStageIndex`. Enforces anti-skip if `StrictSequentialOrder` is true.
    AdvanceStage<public>(Player : player, TargetStageIndex : int) : logic =
        if (not Player.IsActive[] or Checkpoints.Length = 0):
            return false
        if (TargetStageIndex < 0 or TargetStageIndex >= Checkpoints.Length):
            return false

        State := GetOrCreateState(Player)
        if (State.IsFinished?):
            return false
        if (TargetStageIndex <= State.CurrentStage):
            return false

        if (StrictSequentialOrder?, TargetStageIndex <> State.CurrentStage + 1):
            SetBanner(State, "Checkpoint skipped! Return to Stage {State.CurrentStage + 1}", NamedColors.OrangeRed, 2.5)
            if (DebugLog?):
                Print("[obby_parkour] Blocked skip from stage {State.CurrentStage} to {TargetStageIndex}")
            return false

        set State.CurrentStage = TargetStageIndex
        Elapsed := Max(0.0, GetSimulationElapsedTime() - State.RunStartTime)

        # Persist highest stage reached
        Save := ObbyProgressStorage[Player] or obby_player_save{}
        if (TargetStageIndex > Save.HighestStageReached):
            UpdatedHigh := obby_player_save:
                HighestStageReached := TargetStageIndex
                CopyObbyPlayerSave<constructor>(Save)
            if (set ObbyProgressStorage[Player] = UpdatedHigh) {}

        if (Cp := Checkpoints[TargetStageIndex]):
            if (Audio := Cp.OptionalReachAudio?):
                Audio.Play(Player)
            if (Vfx := Cp.OptionalReachVfx?):
                Vfx.Enable()
                Vfx.Restart()
            if (Granter := Cp.OptionalStageRewardGranter?):
                Granter.GrantItem(Player)

        OnStageReached.Emit(obby_stage_info{
            Player := Player
            StageIndex := TargetStageIndex
            TotalStages := Checkpoints.Length
            ElapsedSeconds := Elapsed
        })

        # Check finish (last checkpoint in array)
        if (TargetStageIndex = Checkpoints.Length - 1):
            CompleteRun(Player, State, Elapsed)
        else:
            StageLabel := GetStageDisplayName(TargetStageIndex)
            SetBanner(State, "Checkpoint! {StageLabel} ({FormatObbyTime(Elapsed)})", NamedColors.LimeGreen, 2.0)
            if (DebugLog?):
                Print("[obby_parkour] Reached {StageLabel} in {FormatObbyTime(Elapsed)}")
        return true

    # Resets `Player` back to Stage 0 with a fresh timer and teleports them to the start.
    ResetPlayerRun<public>(Player : player) : void =
        if (not Player.IsActive[]):
            return
        State := GetOrCreateState(Player)
        set State.CurrentStage = 0
        set State.RunStartTime = GetSimulationElapsedTime()
        set State.FinishedRunTime = -1.0
        set State.IsFinished = false
        SetBanner(State, "Run Reset — Go!", NamedColors.Aqua, 1.8)
        WarpToCurrentCheckpoint(Player)

    # Immediately teleports `Player` to their active checkpoint transform (retries +100cm Z if marker prop blocks).
    WarpToCurrentCheckpoint<public>(Player : player) : void =
        if (not Player.IsActive[]):
            return
        State := GetOrCreateState(Player)
        TargetT := ResolveCheckpointTransform(State.CurrentStage)
        if (Char := Player.GetFortCharacter[], Char.IsActive[]):
            if (Char.TeleportTo[TargetT.Translation, TargetT.Rotation]):
                if (DebugLog?):
                    Print("[obby_parkour] Warped to stage {State.CurrentStage} (zOffset={RespawnZOffsetCm})")
            else:
                FallbackPos := TargetT.Translation + vector3{X := 0.0, Y := 0.0, Z := 100.0}
                if (Char.TeleportTo[FallbackPos, TargetT.Rotation]):
                    if (DebugLog?):
                        Print("[obby_parkour] Warped to stage {State.CurrentStage} via +100cm fallback")
        else:
            Player.Respawn(TargetT.Translation, TargetT.Rotation)

    # Clears persisted Personal Best and completion stats for `Player` (useful for QA/admin).
    ResetPlayerPersistence<public>(Player : player) : void =
        if (Player.IsActive[], set ObbyProgressStorage[Player] = obby_player_save{}) {}

    CompleteRun<private>(Player : player, State : obby_player_run_state, RunTime : float) : void =
        set State.IsFinished = true
        set State.FinishedRunTime = RunTime

        Save := ObbyProgressStorage[Player] or obby_player_save{}
        PrevBest := Save.BestTimeSeconds
        IsNewPb : logic = if (PrevBest < 0.0 or RunTime < PrevBest) then true else false
        NewBest := if (IsNewPb?) then RunTime else PrevBest
        NewCompletions := Save.Completions + 1

        UpdatedSave := obby_player_save:
            BestTimeSeconds := NewBest
            HighestStageReached := Max(Save.HighestStageReached, Checkpoints.Length - 1)
            Completions := NewCompletions
            CopyObbyPlayerSave<constructor>(Save)
        if (Player.IsActive[], set ObbyProgressStorage[Player] = UpdatedSave) {}

        if (Granter := OptionalFinishGranter?):
            Granter.GrantItem(Player)
        if (Trig := OptionalFinishTrigger?):
            Trig.Trigger(Player)
        if (Audio := OptionalFinishAudio?):
            Audio.Play(Player)

        BannerMsg : string =
            if (IsNewPb?, PrevBest >= 0.0):
                Delta := PrevBest - RunTime
                "FINISH! {FormatObbyTime(RunTime)} — NEW PB (-{FormatObbyTime(Delta)})!"
            else if (IsNewPb?):
                "FINISH! {FormatObbyTime(RunTime)} — NEW PERSONAL BEST!"
            else:
                "FINISH! {FormatObbyTime(RunTime)} (PB: {FormatObbyTime(PrevBest)})"
        SetBanner(State, BannerMsg, NamedColors.Gold, 4.0)

        OnCourseCompleted.Emit(obby_finish_info{
            Player := Player
            RunTimeSeconds := RunTime
            PreviousBestSeconds := PrevBest
            IsNewPersonalBest := IsNewPb
            TotalCompletions := NewCompletions
        })
        if (DebugLog?):
            Print("[obby_parkour] {BannerMsg}")

    HandleCheckpointTouched<internal>(Agent : agent, StageIndex : int) : void =
        if (Player := player[Agent]):
            AdvanceStage(Player, StageIndex)

    OnEnteredFallZone<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            WarpToCurrentCheckpoint(Player)

    OnResetButtonPressed<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            ResetPlayerRun(Player)

    OnReturnButtonPressed<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            WarpToCurrentCheckpoint(Player)

    InitPlayer<private>(Player : player) : void =
        State := GetOrCreateState(Player)
        if (AutoRespawnOnElimination?):
            Bound := TryBindElimination(Player, State)
            if (not Bound?):
                spawn { WaitAndBindElimination(Player, State) }
        if (ShowHud?):
            EnsurePlayerHud(Player)

    TryBindElimination<private>(Player : player, State : obby_player_run_state) : logic =
        if (State.ElimSub?):
            return true
        if (Player.IsActive[], Char := Player.GetFortCharacter[]):
            Sub := Char.EliminatedEvent().Subscribe(OnPlayerEliminated)
            set State.ElimSub = option{Sub}
            return true
        return false

    WaitAndBindElimination<private>(Player : player, State : obby_player_run_state)<suspends> : void =
        race:
            CancelHudLoopEvent.Await()
            loop:
                if (not Player.IsActive[] or State.ElimSub?):
                    break
                Bound := TryBindElimination(Player, State)
                if (Bound?):
                    break
                Sleep(0.25)

    OnPlayerEliminated<private>(Result : elimination_result) : void =
        if (VictimAgent := Result.EliminatedCharacter.GetAgent[], Player := player[VictimAgent]):
            spawn { RespawnAtCheckpointDeferred(Player) }

    RespawnAtCheckpointDeferred<private>(Player : player)<suspends> : void =
        var Canceled : logic = false
        race:
            block:
                CancelHudLoopEvent.Await()
                set Canceled = true
            Sleep(0.1)
        if (not Canceled?, Player.IsActive[]):
            State := GetOrCreateState(Player)
            TargetT := ResolveCheckpointTransform(State.CurrentStage)
            Player.Respawn(TargetT.Translation, TargetT.Rotation)

    ResolveCheckpointTransform<private>(StageIndex : int)<transacts> : transform =
        if (Cp := Checkpoints[StageIndex]):
            if (Marker := Cp.OptionalRespawnMarker?, Marker.IsValid[]):
                T := Marker.GetTransform()
                return transform{
                    Translation := T.Translation + vector3{X := 0.0, Y := 0.0, Z := RespawnZOffsetCm}
                    Rotation := T.Rotation
                    Scale := vector3{X := 1.0, Y := 1.0, Z := 1.0}
                }
            if (Zone := Cp.OptionalZone?):
                T := Zone.GetTransform()
                return transform{
                    Translation := T.Translation + vector3{X := 0.0, Y := 0.0, Z := RespawnZOffsetCm}
                    Rotation := T.Rotation
                    Scale := vector3{X := 1.0, Y := 1.0, Z := 1.0}
                }
            if (Trig := Cp.OptionalTrigger?):
                T := Trig.GetTransform()
                return transform{
                    Translation := T.Translation + vector3{X := 0.0, Y := 0.0, Z := RespawnZOffsetCm}
                    Rotation := T.Rotation
                    Scale := vector3{X := 1.0, Y := 1.0, Z := 1.0}
                }
        return GetTransform()

    GetStageDisplayName<private>(StageIndex : int)<transacts> : string =
        if (Cp := Checkpoints[StageIndex], Cp.StageName.Length > 0):
            return Cp.StageName
        StageNum := StageIndex + 1
        return "Stage {StageNum}"

    GetOrCreateState<private>(Player : player) : obby_player_run_state =
        if (Existing := RunStates[Player]):
            return Existing
        Created := obby_player_run_state{RunStartTime := GetSimulationElapsedTime()}
        if (set RunStates[Player] = Created) {}
        return Created

    SetBanner<private>(State : obby_player_run_state, Text : string, TextColor : color, DurationSeconds : float) : void =
        set State.BannerText = Text
        set State.BannerColor = TextColor
        set State.BannerExpiresAt = GetSimulationElapsedTime() + Max(0.5, DurationSeconds)

    RunHudLoop<private>()<suspends> : void =
        race:
            CancelHudLoopEvent.Await()
            loop:
                Sleep(0.1)
                Now := GetSimulationElapsedTime()
                Total := Max(1, Checkpoints.Length)
                for (Player : GetPlayspace().GetPlayers()):
                    if (Player.IsActive[]):
                        State := GetOrCreateState(Player)
                        if (Hud := PlayerHuds[Player]):
                            StageNum := State.CurrentStage + 1
                            Elapsed := GetRunElapsedSeconds(Player)
                            Pb := GetPersonalBestSeconds(Player)
                            PbStr := if (Pb >= 0.0) then FormatObbyTime(Pb) else "--:--.-"
                            MainText := "Stage {StageNum}/{Total}  |  {FormatObbyTime(Elapsed)}  |  PB {PbStr}"
                            BannerText := if (Now < State.BannerExpiresAt) then State.BannerText else ""
                            Hud.Update(MainText, BannerText, State.BannerColor)
                        else:
                            EnsurePlayerHud(Player)

    EnsurePlayerHud<private>(Player : player) : void =
        if (PlayerHuds[Player]):
            return
        if (Player.IsActive[], PlayerUI := GetPlayerUI[Player]):
            MainLabel := text_block{
                DefaultText := ObbyMessage("Stage 1/1  |  00:00.0  |  PB --:--.-")
                DefaultTextColor := NamedColors.White
                DefaultShadowOffset := option{vector2{X := 1.5, Y := 1.5}}
                DefaultShadowColor := NamedColors.Black
            }
            BannerLabel := text_block{
                DefaultText := ObbyMessage("")
                DefaultTextColor := NamedColors.Gold
                DefaultShadowOffset := option{vector2{X := 1.5, Y := 1.5}}
                DefaultShadowColor := NamedColors.Black
            }
            Bg := color_block{
                DefaultColor := MakeColorFromSRGB(0.06, 0.07, 0.11)
                DefaultOpacity := 0.78
            }
            TopPill := overlay:
                Slots := array:
                    overlay_slot{Widget := Bg, HorizontalAlignment := horizontal_alignment.Fill, VerticalAlignment := vertical_alignment.Fill}
                    overlay_slot{Widget := MainLabel, Padding := margin{Left := 16.0, Right := 16.0, Top := 6.0, Bottom := 6.0}}

            Col := stack_box:
                Orientation := orientation.Vertical
                Slots := array:
                    stack_box_slot{Widget := TopPill, HorizontalAlignment := horizontal_alignment.Center}
                    stack_box_slot{Widget := BannerLabel, HorizontalAlignment := horizontal_alignment.Center, Padding := margin{Top := 6.0}}

            RootCanvas := canvas:
                Slots := array:
                    canvas_slot:
                        Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.0}, Maximum := vector2{X := 0.5, Y := 0.0}}
                        Alignment := vector2{X := 0.5, Y := 0.0}
                        Offsets := margin{Left := 0.0, Top := 22.0, Right := 0.0, Bottom := 0.0}
                        SizeToContent := true
                        Widget := Col

            PlayerUI.AddWidget(RootCanvas)
            if (set PlayerHuds[Player] = obby_player_hud{RootCanvas := RootCanvas, MainLabel := MainLabel, BannerLabel := BannerLabel}) {}

    OnPlayerAdded<private>(Player : player) : void =
        InitPlayer(Player)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        if (State := RunStates[LeavingPlayer], ESub := State.ElimSub?):
            ESub.Cancel()
        if (Hud := PlayerHuds[LeavingPlayer], PlayerUI := GetPlayerUI[LeavingPlayer]):
            PlayerUI.RemoveWidget(Hud.RootCanvas)

        var RemStates : [player]obby_player_run_state = map{}
        for (K -> V : RunStates, K <> LeavingPlayer):
            if (set RemStates[K] = V) {}
        set RunStates = RemStates

        var RemHuds : [player]obby_player_hud = map{}
        for (K -> V : PlayerHuds, K <> LeavingPlayer):
            if (set RemHuds[K] = V) {}
        set PlayerHuds = RemHuds
