using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# REMOTE EXPLOSIVE ABILITY
# ============================================================================
# Moves an Explosive Device in front of the activating player, detonates it,
# resets it, and returns it to its original idle transform. Guarded by an
# active lock + per-player cooldown so multiple players pressing the remote
# cannot break the explosive reset cycle.
#
# UEFN Setup:
#   1. Place a Signal Remote Manager Device and grant its Signal Remote item.
#   2. Place an Explosive Device (hide underground when idle — its initial
#      transform is cached on start and restored after every reset).
#   3. Place this device and wire both references below.
# ============================================================================

remote_explosive_device<public> := class(creative_device):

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

    # Signaled with the activating agent whenever a blast detonates.
    DetonatedEvent<public> : event(agent) = event(agent){}

    var HomeTransform<private> : transform = transform{}
    var IsDeviceBusy<private> : logic = false
    var ReadyAtByPlayer<private> : [player]float = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set HomeTransform = ExplosiveDevice.GetTransform()
        set Subscriptions += array{
            RemoteManager.PrimarySignalEvent.Subscribe(OnSignalPressed),
            RemoteManager.SecondarySignalEvent.Subscribe(OnSignalPressed),
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        set ReadyAtByPlayer = map{}
        set IsDeviceBusy = false

    # Attempts to trigger the remote explosive for `Agent` (respects cooldown & busy lock).
    TryDetonate<public>(Agent : agent) : logic =
        if (IsDeviceBusy?):
            return false
        if (Player := player[Agent]):
            Now := GetSimulationElapsedTime()
            ReadyAt := ReadyAtByPlayer[Player] or 0.0
            if (Now < ReadyAt):
                return false
            if (set ReadyAtByPlayer[Player] = Now + Max(0.0, CooldownSeconds)) {}
            set IsDeviceBusy = true
            spawn { TriggerExplosion(Agent) }
            return true
        return false

    OnSignalPressed<private>(Agent : agent) : void =
        TryDetonate(Agent)

    TriggerExplosion<private>(Agent : agent)<suspends> : void =
        if (Character := Agent.GetFortCharacter[], Character.IsActive[]):
            ViewLoc := Character.GetViewLocation()
            ViewRot := Character.GetViewRotation()
            TargetLoc := ViewLoc + (ViewRot.GetLocalForward() * ForwardOffsetCm)

            if (ExplosiveDevice.TeleportTo[TargetLoc, ViewRot]) {}
            ExplosiveDevice.Explode(Agent)
            DetonatedEvent.Signal(Agent)
            if (DebugLog?):
                Print("[remote_explosive] Detonated")
            Sleep(Max(0.2, ResetDelaySeconds))
            ExplosiveDevice.Reset()
            if (ExplosiveDevice.TeleportTo[HomeTransform.Translation, HomeTransform.Rotation]) {}
        set IsDeviceBusy = false

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        var Updated : [player]float = map{}
        for (Key -> Val : ReadyAtByPlayer, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set ReadyAtByPlayer = Updated
