using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/BasicShapes }
using { /Verse.org/SceneGraph }
using { /Verse.org/Simulation }
using { /Verse.org/SpatialMath }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# FLOATING PET FOLLOWER (SCENE GRAPH — MULTIPLAYER)
# ============================================================================
# Spawns an independent Scene Graph pet entity per player with smooth easing
# and bobbing. Uses a yaw-only unit basis so pitching the camera up/down never
# pulls the pet into the player. Automatically cleans up when a player leaves.
#
# UEFN Setup:
#   1. Enable Scene Graph in Project Settings (Experimental).
#   2. Place a Button Device to toggle the pet and assign `SpawnPetButton`.
#   3. Swap `sphere{Entity := PetEntity}` with your own mesh component.
# ============================================================================

pet_follow_scene_graph := class(creative_device):

    @editable
    SpawnPetButton : button_device = button_device{}

    @editable
    OffsetForward : float = -90.0

    @editable
    OffsetLeft : float = 85.0

    @editable
    OffsetUp : float = 20.0

    @editable
    PetScale : float = 0.35

    @editable
    EaseSpeed : float = 0.25

    @editable
    PetYawOffsetDegrees : float = 0.0

    var ActivePets : [player]entity = map{}

    OnBegin<override>()<suspends> : void =
        SpawnPetButton.InteractedWithEvent.Subscribe(OnTogglePet)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerLeft)

    OnTogglePet(Agent : agent) : void =
        if (Player := player[Agent]):
            if (ExistingPet := ActivePets[Player]):
                ExistingPet.RemoveFromParent()
                RemovePetEntry(Player)
            else:
                SpawnPetForPlayer(Player)

    OnPlayerLeft(LeavingPlayer : player) : void =
        if (ExistingPet := ActivePets[LeavingPlayer]):
            ExistingPet.RemoveFromParent()
            RemovePetEntry(LeavingPlayer)

    SpawnPetForPlayer(Player : player) : void =
        if (Character := Player.GetFortCharacter[], CharEntity := Character.GetEntity[], SimRoot := CharEntity.GetSimulationEntity[]):
            PetEntity := entity{}
            PetEntity.AddComponents(array{CreatePetMeshComponent(PetEntity)})
            SimRoot.AddEntities(array{PetEntity})

            StartTransform := CharEntity.GetGlobalTransform()
            ScaleVec := vector3{Left := PetScale, Up := PetScale, Forward := PetScale}
            PetEntity.SetGlobalTransform(transform{
                Translation := StartTransform.Translation
                Rotation := StartTransform.Rotation
                Scale := ScaleVec
            })

            if (set ActivePets[Player] = PetEntity) {}
            spawn { FollowPlayerLoop(Player, PetEntity) }

    CreatePetMeshComponent(PetEntity : entity) : component =
        sphere{Entity := PetEntity}

    FollowPlayerLoop(Player : player, PetEntity : entity)<suspends> : void =
        TickSeconds : float = 0.05
        ScaleVec := vector3{Left := PetScale, Up := PetScale, Forward := PetScale}
        SafeEase := Clamp(EaseSpeed, 0.05, 1.0)
        var ElapsedTime : float = 0.0

        loop:
            Sleep(TickSeconds)
            set ElapsedTime += TickSeconds

            if (CurrentPet := ActivePets[Player], CurrentPet = PetEntity):
                if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[], CharEntity := Character.GetEntity[]):
                    CharTransform := CharEntity.GetGlobalTransform()
                    CharYaw := CharTransform.Rotation.GetYawPitchRollDegrees()(0)
                    YawOnlyRot := MakeRotationFromYawPitchRollDegrees(CharYaw, 0.0, 0.0)

                    FlatForward := YawOnlyRot.GetForwardAxis()
                    FlatLeft := YawOnlyRot.GetLeftAxis()
                    Bob := 8.0 * Sin(ElapsedTime * 4.0)

                    TargetPos := CharTransform.Translation + (FlatForward * OffsetForward) + (FlatLeft * OffsetLeft) + vector3{Up := OffsetUp + Bob}
                    CurrentPos := PetEntity.GetGlobalTransform().Translation
                    NextPos := CurrentPos + (TargetPos - CurrentPos) * SafeEase
                    NextRot := MakeRotationFromYawPitchRollDegrees(CharYaw + PetYawOffsetDegrees, 0.0, 0.0)

                    PetEntity.SetGlobalTransform(transform{
                        Translation := NextPos
                        Rotation := NextRot
                        Scale := ScaleVec
                    })
            else:
                break

    RemovePetEntry(PlayerToRemove : player) : void =
        var UpdatedMap : [player]entity = map{}
        for (Key -> Value : ActivePets, Key <> PlayerToRemove):
            if (set UpdatedMap[Key] = Value) {}
        set ActivePets = UpdatedMap
