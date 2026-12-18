using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# SMOOTH PROP FOLLOWER (SINGLE-OWNER — FOLLOWS A SPAWNED PLAYER)
# ============================================================================
# Smoothly moves a single Creative Prop toward a spawned player's live world
# position with an editable XYZ offset and smoothing factor, preserving the
# prop's initial rotation. Cancels any prior follow loop when a new target
# attaches or leaves (no stacked-loop bugs).
#
# UEFN Setup:
#   1. Place any Creative Prop and assign `PropToFollow`.
#   2. Place a Player Spawner Device and assign `TargetSpawner`.
#   3. Tune `OffsetCm`, `StepSeconds`, `SmoothFactor`, and `AllowReassign`
#      (set false to lock the prop to the first spawned player until they leave).
# ============================================================================

prop_follow_player_device<public> := class(creative_device):

    @editable
    PropToFollow : creative_prop = creative_prop{}

    @editable
    TargetSpawner : player_spawner_device = player_spawner_device{}

    @editable
    OffsetCm : vector3 = vector3{X := 0.0, Y := 0.0, Z := 120.0}

    @editable
    SmoothFactor : float = 0.25

    @editable
    StepSeconds : float = 0.08

    # If false, keeps following the current owner until they leave instead of reassigning on another player's spawn.
    @editable
    AllowReassign : logic = true

    @editable
    DebugLog : logic = false

    var InitialRotation<private> : rotation = IdentityRotation()
    var FollowGeneration<private> : int = 0
    var TrackedPlayer<private> : ?player = false
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        if (PropToFollow.IsValid[]):
            set InitialRotation = PropToFollow.GetTransform().Rotation
        set Subscriptions += array{
            TargetSpawner.SpawnedEvent.Subscribe(OnPlayerSpawned),
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        set TrackedPlayer = false
        set FollowGeneration += 1

    # Returns the player currently being followed, if any.
    GetTrackedPlayer<public>()<transacts> : ?player =
        TrackedPlayer

    # Programmatically attaches the prop to follow `Player`.
    AttachToPlayer<public>(Player : player) : void =
        set TrackedPlayer = option{Player}
        set FollowGeneration += 1
        if (DebugLog?):
            Print("[prop_follow_player] Attached prop to player")
        spawn { FollowLoop(Player, FollowGeneration) }

    # Stops following the current player.
    Detach<public>() : void =
        set TrackedPlayer = false
        set FollowGeneration += 1

    OnPlayerSpawned<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            if (not AllowReassign?, Existing := TrackedPlayer?, Existing <> Player, Existing.IsActive[]):
                return
            AttachToPlayer(Player)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        if (Current := TrackedPlayer?, Current = LeavingPlayer):
            Detach()

    FollowLoop<private>(Player : player, ExpectedGen : int)<suspends> : void =
        SafeSmooth := Clamp(SmoothFactor, 0.05, 1.0)
        SafeStep := Max(0.03, StepSeconds)

        loop:
            if (FollowGeneration <> ExpectedGen):
                break
            if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[], PropToFollow.IsValid[]):
                GoalPos := Character.GetTransform().Translation + OffsetCm
                CurPos := PropToFollow.GetTransform().Translation
                NextPos := vector3{
                    X := CurPos.X + (GoalPos.X - CurPos.X) * SafeSmooth
                    Y := CurPos.Y + (GoalPos.Y - CurPos.Y) * SafeSmooth
                    Z := CurPos.Z + (GoalPos.Z - CurPos.Z) * SafeSmooth
                }
                PropToFollow.MoveTo(NextPos, InitialRotation, SafeStep)
            else:
                Sleep(0.2)
