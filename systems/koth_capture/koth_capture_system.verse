using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Fortnite.com/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Colors }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# HARDPOINT / KING OF THE HILL (KOTH) CAPTURE DIRECTOR
# ============================================================================
# Plug-and-play capture point system supporting both Rotating Hardpoint (cycles
# through Hills on a timer) and Domination (all hills live simultaneously).
#   - Multi-player capture speed scaling & automatic Contested pause
#   - Optional rising Flag Prop that smoothly tracks 0% -> 100% capture progress
#   - Auto-managed Beacon waypoints, audio cues, triggers & team scoring
#   - Built-in zero-UMG top-center HUD bar showing hill status, %, & team scores
#
# UEFN Setup (2-minute plug-and-play):
#   1. Place `koth_capture_system_device` and add 1+ entries to `Hills`.
#   2. For each hill, assign `OptionalCenterProp` (or `OptionalBeacon`) and set
#      `CaptureRadiusCm`. Optionally assign `OptionalFlagProp` for a rising flag.
#   3. Choose `Mode` (`RotatingHardpoint` or `Domination`), tune `CaptureSeconds`,
#      `HillDurationSeconds`, and `PointsToWin` — ready to play immediately!
# ============================================================================

koth_mode<public> := enum:
    RotatingHardpoint
    Domination

koth_hill_entry<public> := class<concrete>:
    @editable
    HillName<public> : string = "Hill A"

    # Prop marking the hill center (falls back to OptionalBeacon or device transform).
    @editable
    OptionalCenterProp<public> : ?creative_prop = false

    @editable
    CaptureRadiusCm<public> : float = 350.0

    # Ignores vertical height differences when true (cylinder check).
    @editable
    Use2DDistance<public> : logic = true

    @editable
    OptionalBeacon<public> : ?beacon_device = false

    # Optional prop that rises vertically from its start Z up by `FlagRiseHeightCm` as capture fills 0..100%.
    @editable
    OptionalFlagProp<public> : ?creative_prop = false

    @editable
    FlagRiseHeightCm<public> : float = 250.0

    @editable
    OptionalCapturedTrigger<public> : ?trigger_device = false

    @editable
    OptionalContestedTrigger<public> : ?trigger_device = false

    @editable
    OptionalCapturedAudio<public> : ?audio_player_device = false

    # Runtime state
    var IsActive<internal> : logic = false
    var OwnerTeamIndex<internal> : int = -1
    var CapturingTeamIndex<internal> : int = -1
    var CaptureProgress<internal> : float = 0.0
    var IsContested<internal> : logic = false
    var FlagBaseTransform<internal> : transform = transform{}
    var HasFlagBase<internal> : logic = false
    var ScoreAccumulator<internal> : float = 0.0

koth_capture_info<public> := struct:
    HillIndex<public> : int
    HillName<public> : string
    TeamIndex<public> : int
    PreviousTeamIndex<public> : int

koth_score_info<public> := struct:
    TeamIndex<public> : int
    Score<public> : int
    PointsToWin<public> : int

koth_capture_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:koth_capture_info) : void}

koth_capture_signal_handle<internal> := class(cancelable):
    Owner<public> : koth_capture_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

koth_capture_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []koth_capture_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:koth_capture_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := koth_capture_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        koth_capture_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : koth_capture_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []koth_capture_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

koth_score_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:koth_score_info) : void}

koth_score_signal_handle<internal> := class(cancelable):
    Owner<public> : koth_score_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

koth_score_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []koth_score_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:koth_score_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := koth_score_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        koth_score_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : koth_score_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []koth_score_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

KothMessage<localizes>(Text : string) : message = "{Text}"

koth_player_hud<internal> := class:
    RootCanvas : canvas
    TitleLabel : text_block
    ScoreLabel : text_block
    FillBlock : color_block
    BarWidth : float

    Update(Title : string, ScoreText : string, Fraction : float, BarColor : color) : void =
        TitleLabel.SetText(KothMessage(Title))
        ScoreLabel.SetText(KothMessage(ScoreText))
        Clamped := Clamp(Fraction, 0.0, 1.0)
        FillBlock.SetColor(BarColor)
        FillBlock.SetDesiredSize(vector2{X := Max(1.0, BarWidth * Clamped), Y := 16.0})

koth_capture_system_device<public> := class(creative_device):

    @editable
    Hills : []koth_hill_entry = array{}

    @editable
    Mode : koth_mode = koth_mode.RotatingHardpoint

    # Seconds for 1 player to capture an empty hill from 0% to 100%.
    @editable
    CaptureSeconds : float = 6.0

    # Seconds for uncontested, unowned progress to decay from 100% to 0% (0.0 = no decay).
    @editable
    DecaySeconds : float = 12.0

    # Extra speed multiplier per additional teammate standing on the hill (0.5 = +50% per extra player).
    @editable
    MultiPlayerSpeedBonus : float = 0.5

    # Rotation interval in `RotatingHardpoint` mode (seconds).
    @editable
    HillDurationSeconds : float = 60.0

    @editable
    ScoreTickSeconds : float = 1.0

    @editable
    PointsPerTick : int = 1

    # Score target to win the match (0 = endless scoring).
    @editable
    PointsToWin : int = 100

    @editable
    TickIntervalSeconds : float = 0.15

    # Displays a built-in zero-UMG HUD bar showing hill status, %, and team scores.
    @editable
    ShowHud : logic = true

    @editable
    OptionalMatchWinTrigger : ?trigger_device = false

    @editable
    DebugLog : logic = false

    OnHillCaptured<public> : koth_capture_signal = koth_capture_signal{}
    OnScoreUpdated<public> : koth_score_signal = koth_score_signal{}
    OnMatchWon<public> : koth_score_signal = koth_score_signal{}
    HillRotatedEvent<public> : event(int) = event(int){}

    var ActiveHillIndex<private> : int = 0
    var HillTimeRemaining<private> : float = 0.0
    var MatchFinished<private> : logic = false
    var TeamScores<private> : [int]int = map{}
    var PlayerHuds<private> : [player]koth_player_hud = map{}
    var Subscriptions<private> : []cancelable = array{}
    var CancelLoopEvent<private> : event() = event(){}

    OnBegin<override>()<suspends> : void =
        Playspace := GetPlayspace()
        set Subscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(OnPlayerAdded),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

        for (Hill : Hills):
            if (Flag := Hill.OptionalFlagProp?, Flag.IsValid[]):
                set Hill.FlagBaseTransform = Flag.GetTransform()
                set Hill.HasFlagBase = true

        InitializeHills()

        if (ShowHud?):
            for (Player : Playspace.GetPlayers()):
                EnsurePlayerHud(Player)

        if (Hills.Length > 0):
            spawn { RunCaptureLoop() }

    OnEnd<override>() : void =
        CancelLoopEvent.Signal()
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        for (Player -> Hud : PlayerHuds):
            if (Player.IsActive[], PlayerUI := GetPlayerUI[Player]):
                PlayerUI.RemoveWidget(Hud.RootCanvas)
        set PlayerHuds = map{}
        set TeamScores = map{}
        OnHillCaptured.Clear()
        OnScoreUpdated.Clear()
        OnMatchWon.Clear()

    # Returns the active hill index (primarily for RotatingHardpoint mode).
    GetActiveHillIndex<public>()<transacts> : int =
        ActiveHillIndex

    # Returns normalized capture progress (0.0..1.0) for `HillIndex`.
    GetHillProgress<public>(HillIndex : int)<transacts> : float =
        if (Hill := Hills[HillIndex]):
            return Hill.CaptureProgress
        return 0.0

    # Returns the 1-based owning team index for `HillIndex`, or -1 if neutral.
    GetHillOwnerTeamIndex<public>(HillIndex : int)<transacts> : int =
        if (Hill := Hills[HillIndex]):
            return Hill.OwnerTeamIndex
        return -1

    # Returns true if `HillIndex` is currently contested by 2+ teams.
    IsHillContested<public>(HillIndex : int)<transacts> : logic =
        if (Hill := Hills[HillIndex]):
            return Hill.IsContested
        return false

    # Returns the current score for 1-based `TeamIndex`.
    GetTeamScore<public>(TeamIndex : int)<transacts> : int =
        TeamScores[TeamIndex] or 0

    # Rotates to the next hill immediately (only applies in RotatingHardpoint mode).
    RotateToNextHill<public>() : void =
        if (Mode <> koth_mode.RotatingHardpoint):
            return
        if (Hills.Length <= 1):
            set HillTimeRemaining = Max(5.0, HillDurationSeconds)
            return
        NextIdx := Mod[ActiveHillIndex + 1, Hills.Length] or 0
        SetActiveHardpointHill(NextIdx)

    # Resets all hills, flags, and team scores to start a fresh match.
    ResetMatch<public>() : void =
        set MatchFinished = false
        set TeamScores = map{}
        InitializeHills()
        if (DebugLog?):
            Print("[koth_capture] Match reset")

    InitializeHills<private>() : void =
        for (Idx -> Hill : Hills):
            set Hill.OwnerTeamIndex = -1
            set Hill.CapturingTeamIndex = -1
            set Hill.CaptureProgress = 0.0
            set Hill.IsContested = false
            set Hill.ScoreAccumulator = 0.0
            UpdateFlagVisual(Hill)

            Active :=
                case (Mode):
                    koth_mode.Domination => true
                    koth_mode.RotatingHardpoint => if (Idx = 0) then true else false
            set Hill.IsActive = Active
            if (Beacon := Hill.OptionalBeacon?):
                if (Active?):
                    Beacon.Enable()
                else:
                    Beacon.Disable()

        set ActiveHillIndex = 0
        set HillTimeRemaining = Max(5.0, HillDurationSeconds)

    SetActiveHardpointHill<private>(NewIndex : int) : void =
        for (Idx -> Hill : Hills):
            ShouldBeActive := if (Idx = NewIndex) then true else false
            set Hill.IsActive = ShouldBeActive
            set Hill.OwnerTeamIndex = -1
            set Hill.CapturingTeamIndex = -1
            set Hill.CaptureProgress = 0.0
            set Hill.IsContested = false
            set Hill.ScoreAccumulator = 0.0
            UpdateFlagVisual(Hill)
            if (Beacon := Hill.OptionalBeacon?):
                if (ShouldBeActive?):
                    Beacon.Enable()
                else:
                    Beacon.Disable()

        set ActiveHillIndex = NewIndex
        set HillTimeRemaining = Max(5.0, HillDurationSeconds)
        HillRotatedEvent.Signal(NewIndex)
        if (DebugLog?, ActiveHill := Hills[NewIndex]):
            Print("[koth_capture] Rotated hardpoint -> '{ActiveHill.HillName}' (#{NewIndex})")

    RunCaptureLoop<private>()<suspends> : void =
        SafeTick := Clamp(TickIntervalSeconds, 0.05, 1.0)
        race:
            CancelLoopEvent.Await()
            loop:
                Sleep(SafeTick)
                if (not MatchFinished?):
                    if (Mode = koth_mode.RotatingHardpoint, Hills.Length > 1):
                        set HillTimeRemaining -= SafeTick
                        if (HillTimeRemaining <= 0.0):
                            RotateToNextHill()

                    for (Idx -> Hill : Hills, Hill.IsActive?):
                        if (not MatchFinished?):
                            StepHill(Idx, Hill, SafeTick)

                    if (ShowHud?):
                        RefreshAllHuds()

    StepHill<private>(HillIndex : int, Hill : koth_hill_entry, Dt : float) : void =
        Center := GetHillCenter(Hill)
        SafeRadius := Max(50.0, Hill.CaptureRadiusCm)
        RadiusSq := SafeRadius * SafeRadius

        # Count live players inside radius grouped by 1-based team index.
        var CountsByTeam : [int]int = map{}
        var PresentTeams : []int = array{}
        var AnyPlayerOnHill : ?player = false

        for (Player : GetPlayspace().GetPlayers()):
            if (Player.IsActive[], Char := Player.GetFortCharacter[], Char.IsActive[], not Char.IsDownButNotOut[]):
                Pos := Char.GetTransform().Translation
                if (ComputeDistSq(Center, Pos, Hill.Use2DDistance) <= RadiusSq):
                    TeamIdx := ResolveTeamIndex(Player)
                    PrevCount := CountsByTeam[TeamIdx] or 0
                    if (PrevCount = 0):
                        set PresentTeams += array{TeamIdx}
                    if (set CountsByTeam[TeamIdx] = PrevCount + 1) {}
                    if (not AnyPlayerOnHill?):
                        set AnyPlayerOnHill = option{Player}

        WasContested := Hill.IsContested

        if (PresentTeams.Length >= 2):
            # Contested by 2+ teams -> pause capture and scoring
            set Hill.IsContested = true
            if (not WasContested?):
                if (Trig := Hill.OptionalContestedTrigger?):
                    if (P := AnyPlayerOnHill?):
                        Trig.Trigger(P)
                    else:
                        Trig.Trigger()
                if (DebugLog?):
                    Print("[koth_capture] '{Hill.HillName}' CONTESTED")
            return

        set Hill.IsContested = false

        SafeCapSec := Max(0.25, CaptureSeconds)
        if (PresentTeams.Length = 1, SoloTeam := PresentTeams[0]):
            PlayerCount := CountsByTeam[SoloTeam] or 1
            SpeedMult := 1.0 + Max(0.0, MultiPlayerSpeedBonus) * ((PlayerCount - 1) * 1.0)
            Delta := (Dt / SafeCapSec) * SpeedMult

            if (Hill.OwnerTeamIndex = SoloTeam):
                # Already owned by this team -> top back up to 1.0
                set Hill.CapturingTeamIndex = SoloTeam
                set Hill.CaptureProgress = Min(1.0, Hill.CaptureProgress + Delta)
            else if (Hill.CapturingTeamIndex = SoloTeam or Hill.CaptureProgress <= 0.001):
                # Advancing neutral/own capture (clear any lingering prior owner when starting from ~0)
                if (Hill.CaptureProgress <= 0.001):
                    set Hill.OwnerTeamIndex = -1
                    set Hill.CaptureProgress = 0.0
                set Hill.CapturingTeamIndex = SoloTeam
                set Hill.CaptureProgress = Min(1.0, Hill.CaptureProgress + Delta)
                if (Hill.CaptureProgress >= 1.0):
                    PrevOwner := Hill.OwnerTeamIndex
                    set Hill.OwnerTeamIndex = SoloTeam
                    OnHillCaptured.Emit(koth_capture_info{
                        HillIndex := HillIndex
                        HillName := Hill.HillName
                        TeamIndex := SoloTeam
                        PreviousTeamIndex := PrevOwner
                    })
                    if (Trig := Hill.OptionalCapturedTrigger?):
                        if (P := AnyPlayerOnHill?):
                            Trig.Trigger(P)
                        else:
                            Trig.Trigger()
                    if (Audio := Hill.OptionalCapturedAudio?):
                        Audio.Play()
                    if (DebugLog?):
                        Print("[koth_capture] '{Hill.HillName}' captured by Team {SoloTeam}")
            else:
                # Neutralizing rival team's progress first
                set Hill.CaptureProgress = Max(0.0, Hill.CaptureProgress - Delta)
                if (Hill.CaptureProgress <= 0.001):
                    set Hill.CaptureProgress = 0.0
                    set Hill.OwnerTeamIndex = -1
                    set Hill.CapturingTeamIndex = SoloTeam
        else:
            # Nobody on hill -> decay partial unowned progress
            if (Hill.OwnerTeamIndex < 0, DecaySeconds > 0.0, Hill.CaptureProgress > 0.0):
                set Hill.CaptureProgress = Max(0.0, Hill.CaptureProgress - (Dt / DecaySeconds))
                if (Hill.CaptureProgress <= 0.0):
                    set Hill.CapturingTeamIndex = -1

        # Award periodic score to owning team
        if (Hill.OwnerTeamIndex > 0, PointsPerTick > 0):
            SafeScoreTick := Max(0.1, ScoreTickSeconds)
            set Hill.ScoreAccumulator += Dt
            if (Hill.ScoreAccumulator >= SafeScoreTick):
                set Hill.ScoreAccumulator -= SafeScoreTick
                AwardTeamScore(Hill.OwnerTeamIndex, PointsPerTick)

        UpdateFlagVisual(Hill)

    AwardTeamScore<private>(TeamIndex : int, Amount : int) : void =
        NewScore := (TeamScores[TeamIndex] or 0) + Amount
        if (set TeamScores[TeamIndex] = NewScore) {}
        Info := koth_score_info{TeamIndex := TeamIndex, Score := NewScore, PointsToWin := PointsToWin}
        OnScoreUpdated.Emit(Info)
        if (PointsToWin > 0, NewScore >= PointsToWin, not MatchFinished?):
            set MatchFinished = true
            OnMatchWon.Emit(Info)
            if (WinTrig := OptionalMatchWinTrigger?):
                WinTrig.Trigger()
            if (DebugLog?):
                Print("[koth_capture] Team {TeamIndex} won with {NewScore}/{PointsToWin} pts!")

    UpdateFlagVisual<private>(Hill : koth_hill_entry) : void =
        if (Hill.HasFlagBase?, Flag := Hill.OptionalFlagProp?, Flag.IsValid[]):
            BasePos := Hill.FlagBaseTransform.Translation
            TargetPos := vector3{
                X := BasePos.X
                Y := BasePos.Y
                Z := BasePos.Z + (Hill.FlagRiseHeightCm * Clamp(Hill.CaptureProgress, 0.0, 1.0))
            }
            if (Flag.TeleportTo[TargetPos, Hill.FlagBaseTransform.Rotation]) {}

    GetHillCenter<private>(Hill : koth_hill_entry)<transacts> : vector3 =
        if (Prop := Hill.OptionalCenterProp?, Prop.IsValid[]):
            return Prop.GetTransform().Translation
        if (Beacon := Hill.OptionalBeacon?):
            return Beacon.GetTransform().Translation
        return GetTransform().Translation

    ComputeDistSq<private>(A : vector3, B : vector3, Is2D : logic)<transacts> : float =
        DX := B.X - A.X
        DY := B.Y - A.Y
        if (Is2D?):
            return DX * DX + DY * DY
        DZ := B.Z - A.Z
        return DX * DX + DY * DY + DZ * DZ

    ResolveTeamIndex<private>(Player : player)<transacts> : int =
        TeamCollection := GetPlayspace().GetTeamCollection()
        if (PlayerTeam := TeamCollection.GetTeam[Player]):
            for (Idx -> Candidate : TeamCollection.GetTeams()):
                if (Candidate = PlayerTeam):
                    return Idx + 1
        return 1

    TeamColorFor<private>(TeamIndex : int)<computes> : color =
        case (TeamIndex):
            1 => NamedColors.DodgerBlue
            2 => NamedColors.Crimson
            3 => NamedColors.LimeGreen
            4 => NamedColors.Gold
            _ => NamedColors.LightGray

    BuildScoreText<private>()<transacts> : string =
        var MaxTeam : int = 2
        for (TeamIdx -> _Score : TeamScores):
            if (TeamIdx > MaxTeam):
                set MaxTeam = TeamIdx
        for (Player : GetPlayspace().GetPlayers()):
            if (Player.IsActive[]):
                TeamIdx := ResolveTeamIndex(Player)
                if (TeamIdx > MaxTeam):
                    set MaxTeam = TeamIdx

        GoalStr := if (PointsToWin > 0) then " / {PointsToWin}" else ""
        var Result : string = ""
        for (TeamIdx := 1..MaxTeam):
            Score := TeamScores[TeamIdx] or 0
            Prefix := if (TeamIdx = 1) then "" else "   |   "
            set Result += "{Prefix}Team {TeamIdx}: {Score}{GoalStr}"
        return Result

    ResolveHudHillForPlayer<private>(Player : player)<transacts> : ?koth_hill_entry =
        if (Mode = koth_mode.RotatingHardpoint):
            if (Primary := Hills[ActiveHillIndex]):
                return option{Primary}
        if (Char := Player.GetFortCharacter[], Char.IsActive[]):
            Pos := Char.GetTransform().Translation
            var BestHill : ?koth_hill_entry = false
            var BestDistSq : float = 1.0e30
            for (Hill : Hills, Hill.IsActive?):
                DistSq := ComputeDistSq(GetHillCenter(Hill), Pos, Hill.Use2DDistance)
                if (DistSq < BestDistSq):
                    set BestDistSq = DistSq
                    set BestHill = option{Hill}
            if (BestHill?):
                return BestHill
        if (Fallback := Hills[0]):
            return option{Fallback}
        return false

    RefreshAllHuds<private>() : void =
        if (Hills.Length = 0):
            return

        TimerSuffix :=
            if (Mode = koth_mode.RotatingHardpoint, Hills.Length > 1):
                Secs := Max(0, Ceil[HillTimeRemaining] or 0)
                " ({Secs}s)"
            else:
                ""
        ScoreText := BuildScoreText()

        for (Player : GetPlayspace().GetPlayers()):
            if (Player.IsActive[], PrimaryHill := ResolveHudHillForPlayer(Player)?):
                Pct := Floor[Clamp(PrimaryHill.CaptureProgress, 0.0, 1.0) * 100.0 + 0.5] or 0
                TitleText : string =
                    if (MatchFinished?):
                        "{PrimaryHill.HillName} — MATCH COMPLETE"
                    else if (PrimaryHill.IsContested?):
                        "{PrimaryHill.HillName} — CONTESTED!{TimerSuffix}"
                    else if (PrimaryHill.OwnerTeamIndex > 0):
                        "{PrimaryHill.HillName} — Team {PrimaryHill.OwnerTeamIndex} ({Pct}%){TimerSuffix}"
                    else if (PrimaryHill.CapturingTeamIndex > 0, Pct > 0):
                        "{PrimaryHill.HillName} — Capturing T{PrimaryHill.CapturingTeamIndex} ({Pct}%){TimerSuffix}"
                    else:
                        "{PrimaryHill.HillName} — Neutral{TimerSuffix}"

                BarColor : color =
                    if (PrimaryHill.IsContested?):
                        NamedColors.Orange
                    else if (PrimaryHill.OwnerTeamIndex > 0):
                        TeamColorFor(PrimaryHill.OwnerTeamIndex)
                    else if (PrimaryHill.CapturingTeamIndex > 0):
                        TeamColorFor(PrimaryHill.CapturingTeamIndex)
                    else:
                        NamedColors.LightGray

                if (Hud := PlayerHuds[Player]):
                    Hud.Update(TitleText, ScoreText, PrimaryHill.CaptureProgress, BarColor)
                else:
                    EnsurePlayerHud(Player)
                    if (NewHud := PlayerHuds[Player]):
                        NewHud.Update(TitleText, ScoreText, PrimaryHill.CaptureProgress, BarColor)

    EnsurePlayerHud<private>(Player : player) : void =
        if (PlayerHuds[Player]):
            return
        if (Player.IsActive[], PlayerUI := GetPlayerUI[Player]):
            Width : float = 380.0
            TitleLabel := text_block{
                DefaultText := KothMessage("Capture Point")
                DefaultTextColor := NamedColors.White
                DefaultShadowOffset := option{vector2{X := 1.5, Y := 1.5}}
                DefaultShadowColor := NamedColors.Black
            }
            ScoreLabel := text_block{
                DefaultText := KothMessage("Team 1: 0  |  Team 2: 0")
                DefaultTextColor := NamedColors.LightGray
                DefaultShadowOffset := option{vector2{X := 1.0, Y := 1.0}}
                DefaultShadowColor := NamedColors.Black
            }
            Track := color_block{
                DefaultColor := MakeColorFromSRGB(0.08, 0.09, 0.13)
                DefaultOpacity := 0.85
                DefaultDesiredSize := vector2{X := Width, Y := 16.0}
            }
            Fill := color_block{
                DefaultColor := NamedColors.LightGray
                DefaultDesiredSize := vector2{X := 1.0, Y := 16.0}
            }
            BarOverlay := overlay:
                Slots := array:
                    overlay_slot{Widget := Track, HorizontalAlignment := horizontal_alignment.Left, VerticalAlignment := vertical_alignment.Center}
                    overlay_slot{Widget := Fill, HorizontalAlignment := horizontal_alignment.Left, VerticalAlignment := vertical_alignment.Center}

            PanelBg := color_block{
                DefaultColor := MakeColorFromSRGB(0.05, 0.06, 0.09)
                DefaultOpacity := 0.78
            }
            Col := stack_box:
                Orientation := orientation.Vertical
                Slots := array:
                    stack_box_slot{Widget := TitleLabel, HorizontalAlignment := horizontal_alignment.Center, Padding := margin{Bottom := 4.0}}
                    stack_box_slot{Widget := BarOverlay, HorizontalAlignment := horizontal_alignment.Center}
                    stack_box_slot{Widget := ScoreLabel, HorizontalAlignment := horizontal_alignment.Center, Padding := margin{Top := 4.0}}

            Card := overlay:
                Slots := array:
                    overlay_slot{Widget := PanelBg, HorizontalAlignment := horizontal_alignment.Fill, VerticalAlignment := vertical_alignment.Fill}
                    overlay_slot{Widget := Col, Padding := margin{Left := 14.0, Right := 14.0, Top := 8.0, Bottom := 8.0}}

            RootCanvas := canvas:
                Slots := array:
                    canvas_slot:
                        Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.0}, Maximum := vector2{X := 0.5, Y := 0.0}}
                        Alignment := vector2{X := 0.5, Y := 0.0}
                        Offsets := margin{Left := 0.0, Top := 24.0, Right := 0.0, Bottom := 0.0}
                        SizeToContent := true
                        Widget := Card

            PlayerUI.AddWidget(RootCanvas)
            Hud := koth_player_hud{RootCanvas := RootCanvas, TitleLabel := TitleLabel, ScoreLabel := ScoreLabel, FillBlock := Fill, BarWidth := Width}
            if (set PlayerHuds[Player] = Hud) {}

    OnPlayerAdded<private>(Player : player) : void =
        if (ShowHud?):
            EnsurePlayerHud(Player)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        if (Hud := PlayerHuds[LeavingPlayer], PlayerUI := GetPlayerUI[LeavingPlayer]):
            PlayerUI.RemoveWidget(Hud.RootCanvas)
        var Remaining : [player]koth_player_hud = map{}
        for (K -> V : PlayerHuds, K <> LeavingPlayer):
            if (set Remaining[K] = V) {}
        set PlayerHuds = Remaining
