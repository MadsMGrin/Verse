using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# SMOOTH PROP FOLLOWER (FOLLOWS A SPAWNED PLAYER)
# ============================================================================
# Smoothly moves a Creative Prop toward a player's live world position with an
# editable XYZ offset and smoothing factor. Cancels any prior follow loop when
# a new target attaches or leaves (no stacked-loop bugs).
#
# UEFN Setup:
#   1. Place any Creative Prop and assign `PropToFollow`.
#   2. Place a Player Spawner Device (or trigger) and assign `TargetSpawner`.
#   3. Tune `OffsetCm`, `StepSeconds`, and `SmoothFactor` (0.1 = floaty, 1.0 = snappy).
# ============================================================================

prop_follow_player_device := class(creative_device):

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

    var FollowGeneration : int = 0
    var TrackedPlayer : ?player = false

    OnBegin<override>()<suspends> : void =
        TargetSpawner.SpawnedEvent.Subscribe(OnPlayerSpawned)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)

    OnPlayerSpawned(Agent : agent) : void =
        if (Player := player[Agent]):
            set TrackedPlayer = option{Player}
            set FollowGeneration += 1
            spawn { FollowLoop(Player, FollowGeneration) }

    OnPlayerRemoved(LeavingPlayer : player) : void =
        if (Current := TrackedPlayer?, Current = LeavingPlayer):
            set TrackedPlayer = false
            set FollowGeneration += 1

    FollowLoop(Player : player, ExpectedGen : int)<suspends> : void =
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
                PropToFollow.MoveTo(NextPos, IdentityRotation(), SafeStep)
            else:
                Sleep(0.2)
