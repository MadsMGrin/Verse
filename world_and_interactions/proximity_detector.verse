using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Fortnite.com/Game }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }
using { /Verse.org/Verse }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PROXIMITY DETECTOR (PROP / DEVICE DISTANCE ENTER & EXIT)
# ============================================================================
# Lightweight distance-based enter/exit detector around any Creative Prop,
# Creative Device, or this device itself — without needing oversized Mutator
# Zones. Fires OnEntered once when a live player enters the radius and
# OnExited once when they leave the radius, are eliminated, or disconnect.
# Supports moving props, optional 2D cylinder checks, exit hysteresis, and
# zero-code Trigger Device outputs.
#
# UEFN Setup:
#   1. Place `proximity_detector_device` in your island.
#   2. Optional: assign `OptionalTargetProp` (supports moving props) OR
#      `OptionalTargetDevice` to anchor the sphere on that object. Leave both
#      empty to center the detector on this device's own transform.
#   3. Set `RadiusCm` (e.g. 300.0 = 3m) and `PollIntervalSeconds` (default 0.1).
#   4. Either wire `OptionalOnEnteredTrigger` / `OptionalOnExitedTrigger` for
#      zero-code events, or subscribe from Verse:
#        Detector.OnEnteredEvent.Subscribe(OnPlayerEntered)
#        Detector.OnExitedEvent.Subscribe(OnPlayerExited)
#        Detector.OnExitedDetailEvent.Subscribe(OnPlayerExitedWithReason)
# ============================================================================

proximity_exit_reason<public> := enum:
    LeftRadius
    Eliminated
    PlayerLeft
    Disabled

proximity_exit_info<public> := struct:
    Player<public> : player
    DistanceCm<public> : float
    Reason<public> : proximity_exit_reason

proximity_player_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:player) : void}

proximity_player_signal_handle<internal> := class(cancelable):
    Owner<public> : proximity_player_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

proximity_player_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []proximity_player_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:player) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := proximity_player_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        proximity_player_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : player) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []proximity_player_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

proximity_exit_detail_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:proximity_exit_info) : void}

proximity_exit_detail_signal_handle<internal> := class(cancelable):
    Owner<public> : proximity_exit_detail_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

proximity_exit_detail_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []proximity_exit_detail_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:proximity_exit_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := proximity_exit_detail_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        proximity_exit_detail_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : proximity_exit_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []proximity_exit_detail_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

proximity_elim_binding<internal> := class:
    LeaveEvent<public> : event() = event(){}
    var HasLeft<public> : logic = false
    var ElimSub<public> : ?cancelable = false
    var WatchingRespawn<public> : logic = false

    CancelElimSub<public>()<transacts> : void =
        if (Handle := ElimSub?):
            Handle.Cancel()
            set ElimSub = false

proximity_detector_device<public> := class(creative_device):

    # Optional: Creative Prop to center detection on (supports moving props).
    @editable
    OptionalTargetProp : ?creative_prop = false

    # Optional: Creative Device to center detection on if OptionalTargetProp is unset.
    # If both are unset, centers on this proximity_detector_device's own position.
    @editable
    OptionalTargetDevice : ?creative_device_base = false

    # World-space offset (cm) added to the anchor position.
    @editable
    CenterOffsetCm : vector3 = vector3{}

    # Enter radius in centimeters (300.0 cm = 3 meters).
    @editable
    RadiusCm : float = 300.0

    # Optional extra buffer (cm) beyond RadiusCm before exiting (0.0 = exact radius).
    @editable
    ExitHysteresisCm : float = 0.0

    # When true, ignores Z height difference (horizontal cylinder check).
    @editable
    Use2DDistance : logic = false

    # Seconds between distance checks (clamped to >= 0.03s).
    @editable
    PollIntervalSeconds : float = 0.1

    # Starts detecting automatically on OnBegin when true.
    @editable
    EnabledAtStart : logic = true

    # Optional zero-code output: triggered with the player when they enter.
    @editable
    OptionalOnEnteredTrigger : ?trigger_device = false

    # Optional zero-code output: triggered with the player when they exit.
    @editable
    OptionalOnExitedTrigger : ?trigger_device = false

    @editable
    DebugLog : logic = false

    OnEnteredEvent<public> : proximity_player_signal = proximity_player_signal{}
    OnExitedEvent<public> : proximity_player_signal = proximity_player_signal{}
    OnExitedDetailEvent<public> : proximity_exit_detail_signal = proximity_exit_detail_signal{}

    var ActiveRadiusCm<private> : float = 300.0
    var DetectorEnabled<private> : logic = true
    var RuntimeTargetOverride<private> : ?creative_object = false
    var InsidePlayers<private> : [player]logic = map{}
    var ElimBindings<private> : [player]proximity_elim_binding = map{}
    var Subscriptions<private> : []cancelable = array{}
    var CancelPollEvent<private> : event() = event(){}

    OnBegin<override>()<suspends> : void =
        set ActiveRadiusCm = Max(1.0, RadiusCm)
        set DetectorEnabled = EnabledAtStart

        Playspace := GetPlayspace()
        set Subscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(OnPlayerAdded),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

        for (ExistingPlayer : Playspace.GetPlayers()):
            RegisterPlayerElimination(ExistingPlayer)

        spawn { PollLoop() }

    OnEnd<override>() : void =
        CancelPollEvent.Signal()
        set DetectorEnabled = false
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        for (Player -> Binding : ElimBindings):
            set Binding.HasLeft = true
            Binding.CancelElimSub()
            Binding.LeaveEvent.Signal()
        set ElimBindings = map{}
        set InsidePlayers = map{}
        OnEnteredEvent.Clear()
        OnExitedEvent.Clear()
        OnExitedDetailEvent.Clear()

    # Enables proximity detection.
    Enable<public>() : void =
        set DetectorEnabled = true

    # Disables proximity detection and optionally fires OnExited for current occupants.
    Disable<public>(?FireExitForOccupants : logic = true) : void =
        set DetectorEnabled = false
        if (FireExitForOccupants?):
            ExitAllOccupants(proximity_exit_reason.Disabled)
        else:
            set InsidePlayers = map{}

    IsEnabled<public>()<decides><transacts> : void =
        DetectorEnabled?

    # Dynamically retargets the detector to any Creative Prop or Device (or false to revert).
    SetTargetObject<public>(NewTarget : ?creative_object) : void =
        set RuntimeTargetOverride = NewTarget

    # Updates the detection radius at runtime (clamped to >= 1.0 cm).
    SetRadiusCm<public>(NewRadiusCm : float) : void =
        set ActiveRadiusCm = Max(1.0, NewRadiusCm)

    IsPlayerInside<public>(Player : player)<decides><transacts> : void =
        InsidePlayers[Player]?

    GetPlayersInside<public>()<transacts> : []player =
        var Result : []player = array{}
        for (TrackedPlayer -> IsIn : InsidePlayers):
            if (IsIn?):
                set Result += array{TrackedPlayer}
        return Result

    GetInsideCount<public>()<transacts> : int =
        InsidePlayers.Length

    # Returns the active world-space center of the detector. Fails if the target prop is invalid.
    GetAnchorPosition<public>()<decides><transacts> : vector3 =
        AnchorPos : vector3 =
            if (RuntimeTarget := RuntimeTargetOverride?):
                if (Prop := creative_prop[RuntimeTarget]):
                    Prop.IsValid[]
                    Prop.GetTransform().Translation
                else:
                    RuntimeTarget.GetTransform().Translation
            else if (Prop := OptionalTargetProp?):
                Prop.IsValid[]
                Prop.GetTransform().Translation
            else if (Dev := OptionalTargetDevice?):
                Dev.GetTransform().Translation
            else:
                GetTransform().Translation
        AnchorPos + CenterOffsetCm

    PollLoop<private>()<suspends> : void =
        SafePoll := Max(0.03, PollIntervalSeconds)
        race:
            CancelPollEvent.Await()
            loop:
                if (DetectorEnabled?):
                    EvaluatePlayers()
                Sleep(SafePoll)

    EvaluatePlayers<private>() : void =
        if (Center := GetAnchorPosition[]):
            EnterRadius := Max(1.0, ActiveRadiusCm)
            ExitRadius := EnterRadius + Max(0.0, ExitHysteresisCm)
            EnterRadiusSq := EnterRadius * EnterRadius
            ExitRadiusSq := ExitRadius * ExitRadius

            ActivePlayers := GetPlayspace().GetPlayers()
            for (Player : ActivePlayers):
                IsCurrentlyInside : logic = if (InsidePlayers[Player]?) then true else false

                if (
                    Player.IsActive[]
                    Char := Player.GetFortCharacter[]
                    Char.IsActive[]
                    Char.GetHealth() > 0.0
                ):
                    DistSq := ComputeDistanceSquared(Center, Char.GetTransform().Translation)
                    if (IsCurrentlyInside?):
                        if (DistSq > ExitRadiusSq):
                            HandlePlayerExited(Player, Sqrt(DistSq), proximity_exit_reason.LeftRadius)
                    else:
                        if (DistSq <= EnterRadiusSq):
                            HandlePlayerEntered(Player, Sqrt(DistSq))
                else if (IsCurrentlyInside?):
                    HandlePlayerExited(Player, 0.0, proximity_exit_reason.Eliminated)
        else:
            if (InsidePlayers.Length > 0):
                ExitAllOccupants(proximity_exit_reason.Disabled)

    ComputeDistanceSquared<private>(A : vector3, B : vector3)<transacts> : float =
        DX := B.X - A.X
        DY := B.Y - A.Y
        if (Use2DDistance?):
            return DX * DX + DY * DY
        DZ := B.Z - A.Z
        return DX * DX + DY * DY + DZ * DZ

    HandlePlayerEntered<private>(Player : player, DistanceCm : float) : void =
        if (InsidePlayers[Player]?):
            return
        if (set InsidePlayers[Player] = true) {}

        if (EnterTrig := OptionalOnEnteredTrigger?):
            EnterTrig.Trigger(Player)

        if (DebugLog?):
            Print("[proximity_detector] Player entered ({DistanceCm} cm, inside: {InsidePlayers.Length})")

        OnEnteredEvent.Emit(Player)

    HandlePlayerExited<private>(Player : player, DistanceCm : float, Reason : proximity_exit_reason) : void =
        if (not InsidePlayers[Player]?):
            return

        var Remaining : [player]logic = map{}
        for (Key -> Val : InsidePlayers, Key <> Player):
            if (set Remaining[Key] = Val) {}
        set InsidePlayers = Remaining

        if (ExitTrig := OptionalOnExitedTrigger?):
            ExitTrig.Trigger(Player)

        if (DebugLog?):
            ReasonText := case (Reason):
                proximity_exit_reason.LeftRadius => "LeftRadius"
                proximity_exit_reason.Eliminated => "Eliminated"
                proximity_exit_reason.PlayerLeft => "PlayerLeft"
                proximity_exit_reason.Disabled => "Disabled"
            Print("[proximity_detector] Player exited ({ReasonText}, inside: {InsidePlayers.Length})")

        OnExitedEvent.Emit(Player)
        OnExitedDetailEvent.Emit(proximity_exit_info{
            Player := Player
            DistanceCm := DistanceCm
            Reason := Reason
        })

    ExitAllOccupants<private>(Reason : proximity_exit_reason) : void =
        Occupants := GetPlayersInside()
        for (Occupant : Occupants):
            HandlePlayerExited(Occupant, 0.0, Reason)

    OnPlayerAdded<private>(JoiningPlayer : player) : void =
        RegisterPlayerElimination(JoiningPlayer)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        if (Binding := ElimBindings[LeavingPlayer]):
            set Binding.HasLeft = true
            Binding.CancelElimSub()

            var Remaining : [player]proximity_elim_binding = map{}
            for (Key -> Val : ElimBindings, Key <> LeavingPlayer):
                if (set Remaining[Key] = Val) {}
            set ElimBindings = Remaining

            Binding.LeaveEvent.Signal()

        HandlePlayerExited(LeavingPlayer, 0.0, proximity_exit_reason.PlayerLeft)

    RegisterPlayerElimination<private>(Player : player) : void =
        if (ElimBindings[Player]):
            return

        Binding := proximity_elim_binding{}
        if (set ElimBindings[Player] = Binding) {}

        Bound := BindCharacterElimination(Player, Binding)
        if (not Bound?):
            spawn { WaitForCharacterAndBind(Player, Binding) }

    BindCharacterElimination<private>(Player : player, Binding : proximity_elim_binding) : logic =
        if (Binding.HasLeft?):
            return false
        Binding.CancelElimSub()
        if (Char := Player.GetFortCharacter[]):
            Handle := Char.EliminatedEvent().Subscribe(OnCharacterEliminated)
            set Binding.ElimSub = option{Handle}
            return true
        return false

    WaitForCharacterAndBind<private>(Player : player, Binding : proximity_elim_binding)<suspends> : void =
        race:
            Binding.LeaveEvent.Await()
            loop:
                if (Binding.HasLeft?):
                    break
                Bound := BindCharacterElimination(Player, Binding)
                if (Bound?):
                    break
                Sleep(0.2)

    OnCharacterEliminated<private>(Result : elimination_result) : void =
        if (
            VictimAgent := Result.EliminatedCharacter.GetAgent[]
            VictimPlayer := player[VictimAgent]
        ):
            if (InsidePlayers[VictimPlayer]?):
                DistCm : float =
                    if (Center := GetAnchorPosition[]):
                        Sqrt(ComputeDistanceSquared(Center, Result.EliminatedCharacter.GetTransform().Translation))
                    else:
                        0.0
                HandlePlayerExited(VictimPlayer, DistCm, proximity_exit_reason.Eliminated)

            if (Binding := ElimBindings[VictimPlayer], not Binding.HasLeft?, not Binding.WatchingRespawn?):
                set Binding.WatchingRespawn = true
                spawn { WatchForRespawnAndRebind(VictimPlayer, Binding) }

    WatchForRespawnAndRebind<private>(Player : player, Binding : proximity_elim_binding)<suspends> : void =
        race:
            Binding.LeaveEvent.Await()
            block:
                Sleep(0.2)
                loop:
                    if (Binding.HasLeft?):
                        break
                    if (
                        Player.IsActive[]
                        Char := Player.GetFortCharacter[]
                        Char.IsActive[]
                        Char.GetHealth() > 0.0
                    ):
                        BindCharacterElimination(Player, Binding)
                        break
                    Sleep(0.2)
        set Binding.WatchingRespawn = false
