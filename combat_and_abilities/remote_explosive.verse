using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# REMOTE EXPLOSIVE ABILITY
# ============================================================================
# Moves an Explosive Device in front of the activating player and detonates it,
# then resets it cleanly. Guarded by an active lock + per-player cooldown so
# multiple players pressing the remote cannot break the explosive reset cycle.
#
# UEFN Setup:
#   1. Place a Signal Remote Manager Device and grant its Signal Remote item.
#   2. Place an Explosive Device (hide underground when idle).
#   3. Place this device and wire both references below.
# ============================================================================

remote_explosive_device := class(creative_device):

    @editable
    RemoteManager : signal_remote_manager_device = signal_remote_manager_device{}

    @editable
    ExplosiveDevice : explosive_device = explosive_device{}

    # Distance in front of the player's view to place the blast (cm).
    @editable
    ForwardOffsetCm : float = 120.0

    @editable
    ResetDelaySeconds : float = 1.0

    @editable
    CooldownSeconds : float = 5.0

    @editable
    DebugLog : logic = false

    var IsDeviceBusy : logic = false
    var ReadyAtByPlayer : [player]float = map{}

    OnBegin<override>()<suspends> : void =
        RemoteManager.PrimarySignalEvent.Subscribe(OnSignalPressed)
        RemoteManager.SecondarySignalEvent.Subscribe(OnSignalPressed)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)

    OnSignalPressed(Agent : agent) : void =
        if (IsDeviceBusy?):
            return
        if (Player := player[Agent]):
            Now := GetSimulationElapsedTime()
            ReadyAt := ReadyAtByPlayer[Player] or 0.0
            if (Now < ReadyAt):
                return
            if (set ReadyAtByPlayer[Player] = Now + Max(0.0, CooldownSeconds)) {}
            set IsDeviceBusy = true
            spawn { TriggerExplosion(Agent) }

    TriggerExplosion(Agent : agent)<suspends> : void =
        if (Character := Agent.GetFortCharacter[], Character.IsActive[]):
            ViewLoc := Character.GetViewLocation()
            ViewRot := Character.GetViewRotation()
            TargetLoc := ViewLoc + (ViewRot.GetLocalForward() * ForwardOffsetCm)

            if (ExplosiveDevice.TeleportTo[TargetLoc, ViewRot]) {}
            ExplosiveDevice.Explode(Agent)
            if (DebugLog?):
                Print("[remote_explosive] Detonated")
            Sleep(Max(0.2, ResetDelaySeconds))
            ExplosiveDevice.Reset()
        set IsDeviceBusy = false

    OnPlayerRemoved(LeavingPlayer : player) : void =
        var Updated : [player]float = map{}
        for (Key -> Val : ReadyAtByPlayer, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set ReadyAtByPlayer = Updated
