using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PROP POSE ANIMATOR (Root Transform Animator)
# ============================================================================
# Smoothly animates any Creative Prop across N @editable poses (position,
# rotation, and optional scale). Reusable primitive for doors, elevators,
# drawbridges, secret walls, chests, and moving platforms.
#
# Modes:
#   - Toggle:      Switches between Pose 0 (start) and Pose 1 (open/end).
#   - StepForward: Advances to the next pose (0 -> 1 -> ... -> N-1 -> 0).
#   - OneShot:     Plays through all poses once (0 -> 1 -> ... -> N-1).
#   - Loop:        Continuously cycles 0 -> 1 -> ... -> N-1 -> 0 -> ...
#   - PingPong:    Continuously sweeps 0 -> 1 -> ... -> N-1 -> ... -> 0 -> ...
#
# UEFN Setup (3-Step Door / Elevator):
#   1. Place any Creative Prop and assign `TargetProp`.
#   2. Add 1+ entries to `Poses` (set PositionOffsetCm / YawDegrees /
#      PitchDegrees / RollDegrees, OR assign an `OptionalMarkerProp`).
#      Pose 0 is automatically the prop's starting transform.
#   3. Assign `OptionalButton` or `OptionalTrigger` (or enable `StartOnBegin`
#      for Loop / PingPong moving platforms).
# ============================================================================

prop_pose_mode<public> := enum:
    Toggle
    StepForward
    OneShot
    Loop
    PingPong

prop_pose_retrigger_policy<public> := enum:
    IgnoreWhileMoving
    InterruptAndRedirect

prop_pose<public> := class<concrete>:
    # Translation offset in cm from the prop's starting position (ignored if OptionalMarkerProp is set).
    @editable
    PositionOffsetCm : vector3 = vector3{X := 0.0, Y := 0.0, Z := 0.0}

    # Rotation offsets in degrees applied on top of the prop's starting rotation (ignored if OptionalMarkerProp is set).
    @editable
    YawDegrees : float = 0.0

    @editable
    PitchDegrees : float = 0.0

    @editable
    RollDegrees : float = 0.0

    # Optional scale multiplier applied to the prop's starting scale (ignored if OptionalMarkerProp is set).
    @editable
    ScaleMultiplier : vector3 = vector3{X := 1.0, Y := 1.0, Z := 1.0}

    # If assigned and valid, copies this prop's exact world transform instead of using offsets above.
    @editable
    OptionalMarkerProp : ?creative_prop = false

    # Seconds to reach this pose. Negative values use the device's DefaultMoveDurationSeconds.
    @editable
    MoveDurationSeconds : float = -1.0

    # Seconds to pause after reaching this pose (Loop / PingPong / OneShot). Negative values use DefaultPauseSeconds.
    @editable
    PauseSeconds : float = -1.0

prop_pose_resolved<internal> := struct:
    TargetTransform : transform
    DurationSeconds : float
    PauseSeconds : float

prop_pose_animator_device<public> := class(creative_device):

    @editable
    TargetProp : creative_prop = creative_prop{}

    @editable
    Mode : prop_pose_mode = prop_pose_mode.Toggle

    @editable
    Poses : []prop_pose = array{}

    # When true, the prop's initial placed transform is automatically Pose 0.
    @editable
    IncludeStartPoseAsIndexZero : logic = true

    # When true, PositionOffsetCm is rotated by the prop's starting rotation (local space).
    @editable
    UseLocalSpaceOffsets : logic = false

    @editable
    DefaultMoveDurationSeconds : float = 1.5

    @editable
    DefaultPauseSeconds : float = 0.5

    # If > 0.0, automatically returns to Pose 0 after staying at a non-zero pose (Toggle / StepForward / OneShot).
    @editable
    AutoReturnDelaySeconds : float = 0.0

    # Controls what happens when triggered while a MoveTo is already in progress.
    @editable
    RetriggerPolicy : prop_pose_retrigger_policy = prop_pose_retrigger_policy.IgnoreWhileMoving

    # Automatically starts animation on game begin (useful for Loop / PingPong platforms).
    @editable
    StartOnBegin : logic = false

    @editable
    OptionalButton : ?button_device = false

    @editable
    OptionalTrigger : ?trigger_device = false

    @editable
    DebugLog : logic = false

    # Fires with the pose index whenever the prop arrives at a pose.
    PoseReachedEvent<public> : event(int) = event(int){}

    var ResolvedPoses : []prop_pose_resolved = array{}
    var CurrentPoseIndex : int = 0
    var TargetPoseIndex : int = 0
    var IsMoving : logic = false
    var IsPlaying : logic = false
    var MoveGeneration<private> : int = 0
    var HasInitialized<private> : logic = false
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        if (Button := OptionalButton?):
            set Subscriptions += array{Button.InteractedWithEvent.Subscribe(OnButtonInteracted)}
        if (Trigger := OptionalTrigger?):
            set Subscriptions += array{Trigger.TriggeredEvent.Subscribe(OnTriggerActivated)}

        if (not TargetProp.IsValid[]):
            if (DebugLog?):
                Print("[prop_pose_animator] TargetProp is invalid at OnBegin; animator disabled.")
            return

        BuildResolvedPoses()
        set HasInitialized = true

        if (ResolvedPoses.Length < 2):
            if (DebugLog?):
                Print("[prop_pose_animator] Fewer than 2 poses configured; nothing to animate.")
            return

        if (StartOnBegin?):
            Activate()

    OnEnd<override>() : void =
        StopPlayback()
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}

    BuildResolvedPoses() : void =
        BaseTransform := TargetProp.GetTransform()
        SafeDefaultDuration := Max(0.0, DefaultMoveDurationSeconds)
        SafeDefaultPause := Max(0.0, DefaultPauseSeconds)

        var Built : []prop_pose_resolved = array{}
        if (IncludeStartPoseAsIndexZero?):
            set Built += array{
                prop_pose_resolved{
                    TargetTransform := BaseTransform
                    DurationSeconds := SafeDefaultDuration
                    PauseSeconds := SafeDefaultPause
                }
            }

        for (Pose : Poses):
            Duration := if (Pose.MoveDurationSeconds >= 0.0) then Pose.MoveDurationSeconds else SafeDefaultDuration
            Pause := if (Pose.PauseSeconds >= 0.0) then Pose.PauseSeconds else SafeDefaultPause
            DestTransform := ComputePoseTransform(BaseTransform, Pose)
            set Built += array{
                prop_pose_resolved{
                    TargetTransform := DestTransform
                    DurationSeconds := Duration
                    PauseSeconds := Pause
                }
            }

        set ResolvedPoses = Built
        set CurrentPoseIndex = 0
        set TargetPoseIndex = 0

    ComputePoseTransform(BaseTransform : transform, Pose : prop_pose) : transform =
        if (Marker := Pose.OptionalMarkerProp?, Marker.IsValid[]):
            return Marker.GetTransform()

        Offset := if (UseLocalSpaceOffsets?) then BaseTransform.Rotation.RotateVector(Pose.PositionOffsetCm) else Pose.PositionOffsetCm
        TargetTranslation := BaseTransform.Translation + Offset
        TargetRotation := BaseTransform.Rotation
            .ApplyYaw(DegreesToRadians(Pose.YawDegrees))
            .ApplyPitch(DegreesToRadians(Pose.PitchDegrees))
            .ApplyRoll(DegreesToRadians(Pose.RollDegrees))
        TargetScale := vector3{
            X := BaseTransform.Scale.X * Pose.ScaleMultiplier.X
            Y := BaseTransform.Scale.Y * Pose.ScaleMultiplier.Y
            Z := BaseTransform.Scale.Z * Pose.ScaleMultiplier.Z
        }
        return transform{
            Translation := TargetTranslation
            Rotation := TargetRotation
            Scale := TargetScale
        }

    OnButtonInteracted(Agent : agent) : void =
        Activate()

    OnTriggerActivated(MaybeAgent : ?agent) : void =
        Activate()

    # Triggers the animator according to its configured Mode.
    Activate<public>() : void =
        if (not CanAnimate[]):
            return

        case (Mode):
            prop_pose_mode.Toggle =>
                Toggle()
            prop_pose_mode.StepForward =>
                if (IsMoving?, RetriggerPolicy = prop_pose_retrigger_policy.IgnoreWhileMoving):
                    return
                NextIndex := if (TargetPoseIndex + 1 < ResolvedPoses.Length) then TargetPoseIndex + 1 else 0
                GoToPoseInternal(NextIndex, true)
            prop_pose_mode.OneShot =>
                if (IsMoving?, RetriggerPolicy = prop_pose_retrigger_policy.IgnoreWhileMoving):
                    return
                StartPlayback()
            prop_pose_mode.Loop =>
                if (IsPlaying?):
                    StopPlayback()
                else:
                    StartPlayback()
            prop_pose_mode.PingPong =>
                if (IsPlaying?):
                    StopPlayback()
                else:
                    StartPlayback()

    # Toggles between Pose 0 and Pose 1 (or returns to Pose 0 from any other pose).
    Toggle<public>() : void =
        if (not CanAnimate[]):
            return
        if (IsMoving?, RetriggerPolicy = prop_pose_retrigger_policy.IgnoreWhileMoving):
            return

        NextIndex := if (TargetPoseIndex = 0) then 1 else 0
        GoToPoseInternal(NextIndex, true)

    # Smoothly moves the prop to a specific pose index (0 .. PoseCount - 1).
    GoToPose<public>(PoseIndex : int) : void =
        if (not CanAnimate[]):
            return
        if (IsMoving?, RetriggerPolicy = prop_pose_retrigger_policy.IgnoreWhileMoving):
            return
        if (PoseIndex < 0 or PoseIndex >= ResolvedPoses.Length):
            return

        GoToPoseInternal(PoseIndex, true)

    # Immediately teleports the prop to a specific pose index and cancels any active animation.
    SnapToPose<public>(PoseIndex : int) : void =
        if (not CanAnimate[]):
            return
        if (Pose := ResolvedPoses[PoseIndex]):
            set MoveGeneration += 1
            set IsMoving = false
            set IsPlaying = false
            if (TargetProp.TeleportTo[Pose.TargetTransform]):
                set CurrentPoseIndex = PoseIndex
                set TargetPoseIndex = PoseIndex
                PoseReachedEvent.Signal(PoseIndex)

    # Starts OneShot, Loop, or PingPong playback from the current pose.
    StartPlayback<public>() : void =
        if (not CanAnimate[]):
            return
        set MoveGeneration += 1
        set IsPlaying = true
        ExpectedGen := MoveGeneration
        spawn { PlaybackLoop(ExpectedGen) }

    # Stops any active playback or pending auto-return without snapping the prop.
    StopPlayback<public>() : void =
        set MoveGeneration += 1
        set IsPlaying = false
        set IsMoving = false

    GetCurrentPoseIndex<public>()<transacts> : int =
        return CurrentPoseIndex

    GetPoseCount<public>()<transacts> : int =
        return ResolvedPoses.Length

    IsAnimating<public>()<transacts> : logic =
        return IsMoving

    CanAnimate()<transacts><decides> : void =
        HasInitialized?
        ResolvedPoses.Length >= 2
        TargetProp.IsValid[]

    GoToPoseInternal(PoseIndex : int, AllowAutoReturn : logic) : void =
        set MoveGeneration += 1
        set IsPlaying = false
        set TargetPoseIndex = PoseIndex
        ExpectedGen := MoveGeneration
        spawn { MoveToSinglePoseTask(PoseIndex, ExpectedGen, AllowAutoReturn) }

    MoveToSinglePoseTask(PoseIndex : int, ExpectedGen : int, AllowAutoReturn : logic)<suspends> : void =
        Reached := MoveStepToPose(PoseIndex, ExpectedGen)
        if (not Reached? or MoveGeneration <> ExpectedGen):
            return

        if (AllowAutoReturn?, AutoReturnDelaySeconds > 0.0, PoseIndex <> 0):
            Sleep(AutoReturnDelaySeconds)
            if (MoveGeneration <> ExpectedGen):
                return
            if (not TargetProp.IsValid[]):
                return
            set TargetPoseIndex = 0
            MoveStepToPose(0, ExpectedGen)

    PlaybackLoop(ExpectedGen : int)<suspends> : void =
        PoseCount := ResolvedPoses.Length
        if (PoseCount < 2):
            set IsPlaying = false
            return

        var Direction : int = 1
        var NextIndex : int = CurrentPoseIndex
        if (Mode = prop_pose_mode.OneShot, NextIndex >= PoseCount - 1):
            set NextIndex = -1

        loop:
            if (MoveGeneration <> ExpectedGen or not IsPlaying?):
                break
            if (not TargetProp.IsValid[]):
                if (DebugLog?):
                    Print("[prop_pose_animator] TargetProp became invalid during playback; stopping.")
                set IsPlaying = false
                set IsMoving = false
                break

            case (Mode):
                prop_pose_mode.Loop =>
                    set NextIndex = if (NextIndex + 1 < PoseCount) then NextIndex + 1 else 0
                prop_pose_mode.PingPong =>
                    if (NextIndex + Direction >= PoseCount):
                        set Direction = -1
                    else if (NextIndex + Direction < 0):
                        set Direction = 1
                    set NextIndex += Direction
                _ =>
                    if (NextIndex + 1 >= PoseCount):
                        set IsPlaying = false
                        if (AutoReturnDelaySeconds > 0.0, CurrentPoseIndex <> 0):
                            Sleep(AutoReturnDelaySeconds)
                            if (MoveGeneration = ExpectedGen, TargetProp.IsValid[]):
                                set TargetPoseIndex = 0
                                MoveStepToPose(0, ExpectedGen)
                        break
                    set NextIndex += 1

            set TargetPoseIndex = NextIndex
            Reached := MoveStepToPose(NextIndex, ExpectedGen)
            if (not Reached? or MoveGeneration <> ExpectedGen):
                break

            if (Pose := ResolvedPoses[NextIndex], Pose.PauseSeconds > 0.0):
                Sleep(Pose.PauseSeconds)

    MoveStepToPose(PoseIndex : int, ExpectedGen : int)<suspends> : logic =
        if (MoveGeneration <> ExpectedGen):
            return false
        if (not TargetProp.IsValid[]):
            if (DebugLog?):
                Print("[prop_pose_animator] TargetProp is invalid; aborting move.")
            set IsMoving = false
            return false

        if (Pose := ResolvedPoses[PoseIndex]):
            if (Pose.DurationSeconds <= 0.0):
                if (TargetProp.TeleportTo[Pose.TargetTransform]):
                    if (MoveGeneration = ExpectedGen):
                        set CurrentPoseIndex = PoseIndex
                        set IsMoving = false
                        PoseReachedEvent.Signal(PoseIndex)
                        return true
                return false

            set IsMoving = true
            Result := TargetProp.MoveTo(Pose.TargetTransform, Pose.DurationSeconds)
            if (MoveGeneration <> ExpectedGen):
                return false

            set IsMoving = false
            if (Result = move_to_result.DestinationReached):
                set CurrentPoseIndex = PoseIndex
                PoseReachedEvent.Signal(PoseIndex)
                return true
            else:
                if (DebugLog?):
                    Print("[prop_pose_animator] MoveTo did not reach pose {PoseIndex}.")
                return false

        return false
