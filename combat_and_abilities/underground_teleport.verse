using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# UNDERGROUND / VERTICAL PHASE TELEPORT
# ============================================================================
# Teleports the activating player vertically down to an underground layer (e.g.
# a hidden room below the map), then automatically returns them to the surface
# after `DurationSeconds` (or when they press the Secondary Signal).
#
# Multiplayer-safe: uses direct `fort_character.TeleportTo` per player — zero
# shared teleporter devices and zero leaked follow loops.
# Note: ensure the underground room has a flat ceiling/floor matching `SurfaceZ`
# (or your return elevation) so players cannot clip into terrain on return.
#
# UEFN Setup:
#   1. Place a Signal Remote Manager Device and grant its Signal Remote item.
#   2. Build an underground floor/room at `UndergroundZ` (or set `UseRelativeOffset`).
#   3. Place this device, assign `RemoteManager`, and tune heights & duration.
# ============================================================================

underground_teleport_device<public> := class(creative_device):

    @editable
    RemoteManager : signal_remote_manager_device = signal_remote_manager_device{}

    # If true, teleports by -RelativeDropCm from current Z; if false, teleports to exact UndergroundZ.
    @editable
    UseRelativeOffset : logic = false

    @editable
    UndergroundZ : float = 150.0

    @editable
    SurfaceZ : float = 500.0

    @editable
    RelativeDropCm : float = 350.0

    @editable
    DurationSeconds : float = 10.0

    @editable
    CooldownSeconds : float = 15.0

    @editable
    DebugLog : logic = false

    var IsUnderground<private> : [player]logic = map{}
    var SavedReturnZ<private> : [player]float = map{}
    var ReadyAtByPlayer<private> : [player]float = map{}
    var PhaseGenByPlayer<private> : [player]int = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{
            RemoteManager.PrimarySignalEvent.Subscribe(OnPrimaryPressed),
            RemoteManager.SecondarySignalEvent.Subscribe(OnSecondaryPressed),
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        set IsUnderground = map{}
        set SavedReturnZ = map{}
        set ReadyAtByPlayer = map{}
        set PhaseGenByPlayer = map{}

    # Returns true if `Player` is currently phased underground.
    IsPlayerUnderground<public>(Player : player)<transacts> : logic =
        IsUnderground[Player] or false

    # Immediately returns `Player` to the surface if currently underground (no-op otherwise).
    ReturnPlayerToSurface<public>(Player : player) : void =
        if (not IsUnderground[Player]?):
            return
        NextGen := (PhaseGenByPlayer[Player] or 0) + 1
        if (set PhaseGenByPlayer[Player] = NextGen) {}
        if (set IsUnderground[Player] = false) {}
        if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[]):
            CurrentTransform := Character.GetTransform()
            CurrentPos := CurrentTransform.Translation
            TargetUpZ := SavedReturnZ[Player] or SurfaceZ
            if (Character.TeleportTo[vector3{X := CurrentPos.X, Y := CurrentPos.Y, Z := TargetUpZ}, CurrentTransform.Rotation]):
                if (DebugLog?):
                    Print("[underground_teleport] Returned player to surface")

    # Attempts to phase `Player` underground (respects active state and cooldown).
    TryTeleportUnderground<public>(Player : player) : logic =
        if (Active := IsUnderground[Player], Active?):
            return false
        Now := GetSimulationElapsedTime()
        ReadyAt := ReadyAtByPlayer[Player] or 0.0
        if (Now < ReadyAt):
            return false
        if (Character := Player.GetFortCharacter[], Character.IsActive[]):
            CurrentTransform := Character.GetTransform()
            CurrentPos := CurrentTransform.Translation
            TargetDownZ : float =
                if (UseRelativeOffset?):
                    CurrentPos.Z - RelativeDropCm
                else:
                    UndergroundZ
            ReturnZ : float =
                if (UseRelativeOffset?):
                    CurrentPos.Z
                else:
                    SurfaceZ

            if (Character.TeleportTo[vector3{X := CurrentPos.X, Y := CurrentPos.Y, Z := TargetDownZ}, CurrentTransform.Rotation]):
                if (set IsUnderground[Player] = true) {}
                if (set SavedReturnZ[Player] = ReturnZ) {}
                if (set ReadyAtByPlayer[Player] = Now + Max(0.0, CooldownSeconds)) {}
                NextGen := (PhaseGenByPlayer[Player] or 0) + 1
                if (set PhaseGenByPlayer[Player] = NextGen) {}
                if (DebugLog?):
                    Print("[underground_teleport] Teleported player underground")
                spawn { AutoReturnAfterDelay(Player, NextGen) }
                return true
        return false

    OnPrimaryPressed<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            TryTeleportUnderground(Player)

    OnSecondaryPressed<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            if (Active := IsUnderground[Player], Active?):
                ReturnPlayerToSurface(Player)

    AutoReturnAfterDelay<private>(Player : player, ExpectedGen : int)<suspends> : void =
        var EliminatedEarly : logic = false
        if (Character := Player.GetFortCharacter[]):
            race:
                Sleep(Max(0.5, DurationSeconds))
                block:
                    Character.EliminatedEvent().Await()
                    set EliminatedEarly = true
        else:
            Sleep(Max(0.5, DurationSeconds))

        if (CurrentGen := PhaseGenByPlayer[Player], CurrentGen = ExpectedGen):
            if (EliminatedEarly?):
                if (set IsUnderground[Player] = false) {}
                return
            if (Active := IsUnderground[Player], Active?):
                ReturnPlayerToSurface(Player)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        var UpdatedUnder : [player]logic = map{}
        for (Key -> Val : IsUnderground, Key <> LeavingPlayer):
            if (set UpdatedUnder[Key] = Val) {}
        set IsUnderground = UpdatedUnder

        var UpdatedZ : [player]float = map{}
        for (Key -> Val : SavedReturnZ, Key <> LeavingPlayer):
            if (set UpdatedZ[Key] = Val) {}
        set SavedReturnZ = UpdatedZ

        var UpdatedReady : [player]float = map{}
        for (Key -> Val : ReadyAtByPlayer, Key <> LeavingPlayer):
            if (set UpdatedReady[Key] = Val) {}
        set ReadyAtByPlayer = UpdatedReady

        var UpdatedGen : [player]int = map{}
        for (Key -> Val : PhaseGenByPlayer, Key <> LeavingPlayer):
            if (set UpdatedGen[Key] = Val) {}
        set PhaseGenByPlayer = UpdatedGen
