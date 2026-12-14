using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/BasicShapes }
using { /Verse.org/SceneGraph }
using { /Verse.org/Simulation }
using { /Verse.org/SpatialMath }

#    _______ .______    __  .__   __.  _______ .______   .__   __.     ______ .______    _______     ___   .___________. _______     _____.
#   /  _____||   _  \  |  | |  \ |  | |   ____||   _  \  |  \ |  |    /      ||   _  \  |   ____|   /   \  |           ||   ____|   /     |
#  |  |  __  |  |_)  | |  | |   \|  | |  |__   |  |_)  | |   \|  |   |  ,----'|  |_)  | |  |__     /  ^  \ `---|  |----`|  |__     |   (--`
#  |  | |_ | |      /  |  | |  . `  | |   __|  |      /  |  . `  |   |  |     |      /  |   __|   /  /_\  \    |  |     |   __|     \   \  
#  |  |__| | |  |\  \-.|  | |  |\   | |  |____ |  |\  \-.|  |\   |   |  `----.|  |\  \-.|  |____ /  _____  \   |  |     |  |____  .--)   | 
#   \______| | _| `.__||__| |__| \__| |_______|| _| `.__||__| \__|    \______|| _| `.__||_______/__/     \__\  |__|     |_______| |_____/  

#Discord: @Grinern
#Twitter: @GrinernCreates
#Youtube: @GrinernCreates

# ============================================================================
# PET FOLLOW (SCENE GRAPH VERSION)
# ============================================================================
# Spawns a Scene Graph entity at runtime and smoothly eases it behind/beside
# the player with a hovering bob animation.
#
# Why Scene Graph instead of Creative Props?
#   - You can spawn/despawn entities dynamically per player in pure Verse without
#     pre-placing a pool of Building Props in your level.
#   - Uses /Verse.org/SpatialMath (Left-Up-Forward coordinates) directly from
#     the character's Scene Graph entity (CharEntity.GetGlobalTransform()).
#
# HOW TO USE A CUSTOM MESH / PREFAB INSTEAD OF THE DEFAULT SPHERE:
#   1. Import your 3D pet mesh (.fbx / .glb) into your UEFN Content Browser.
#   2. Build Verse Code once — UEFN automatically generates a Scene Graph mesh
#      component class named after your Static Mesh asset (in Assets.digest.verse).
#   3. In CreatePetMeshComponent() below, replace:
#          sphere{Entity := PetEntity}
#      with your generated mesh component, for example:
#          MyPetFolder.SM_CuteCat{Entity := PetEntity}
#   4. Or create a Scene Graph Prefab (Content Browser -> Right Click -> Entity
#      Prefab Definition), add your mesh/VFX/light components inside it, and
#      instantiate that prefab class directly instead of a bare `entity{}`.
#
# UEFN Setup:
#   1. Place this Verse device in your level.
#   2. Place a Button Device and assign it to SpawnPetButton in the Details panel.
#   3. Press Play and interact with the button — a hovering sphere pet spawns and
#      follows you!
#
# Official Epic Documentation (Scene Graph & Entities/Components):
#   - Scene Graph Overview:
#     https://dev.epicgames.com/documentation/en-us/uefn/scene-graph-in-unreal-editor-for-fortnite
#   - Working with Entities and Components:
#     https://dev.epicgames.com/documentation/en-us/uefn/working-with-entities-and-components-in-unreal-editor-for-fortnite
#   - Creating Prefabs in Scene Graph:
#     https://dev.epicgames.com/documentation/en-us/uefn/prefabs-and-prefab-instances-in-unreal-editor-for-fortnite
# ============================================================================

pet_follow_scene_graph := class(creative_device):

    # Interacting with this button spawns (or removes) the player's Scene Graph pet.
    @editable
    SpawnPetButton : button_device = button_device{}

    # Pet offset in Scene Graph coordinates (cm):
    #   Forward < 0 -> behind the player
    #   Left > 0    -> to the player's left (Left < 0 -> to the player's right)
    #   Up > 0      -> above the player's center
    @editable
    OffsetForward : float = -90.0

    @editable
    OffsetLeft : float = 85.0

    @editable
    OffsetUp : float = 20.0

    # Uniform scale of the spawned pet entity (0.35 makes the default sphere pet-sized).
    @editable
    PetScale : float = 0.35

    # How fast the pet catches up each tick (0.0 to 1.0; higher = snappier).
    @editable
    EaseSpeed : float = 0.25

    # Extra yaw rotation if your custom mesh faces sideways (e.g. 90.0 degrees).
    @editable
    PetYawOffsetDegrees : float = 0.0

    # Tracks each player's currently spawned pet entity so we can toggle/clean it up.
    var ActivePets : [player]entity = map{}

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Pet Follow (Scene Graph) Script Started")
        SpawnPetButton.InteractedWithEvent.Subscribe(OnTogglePet)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerLeft)

    # Toggles a Scene Graph pet on/off for the player who pressed the button.
    OnTogglePet(Agent : agent) : void =
        if (Player := player[Agent]):
            if (ExistingPet := ActivePets[Player]):
                # Remove existing pet entity from the scene.
                ExistingPet.RemoveFromParent()
                RemovePetEntry(Player)
                Print("Removed Scene Graph pet.")
            else:
                SpawnPetForPlayer(Player)

    OnPlayerLeft(Player : player) : void =
        if (ExistingPet := ActivePets[Player]):
            ExistingPet.RemoveFromParent()
            RemovePetEntry(Player)

    SpawnPetForPlayer(Player : player) : void =
        # 1. Get the simulation root entity so we can attach our new pet entity to the world.
        #    Note: attaching directly to the character entity does NOT follow pawn movement,
        #    so we parent to the simulation root and update its global transform smoothly.
        if (Character := Player.GetFortCharacter[], CharEntity := Character.GetEntity[], SimRoot := CharEntity.GetSimulationEntity[]):
            # 2. Create a fresh entity and attach a visual mesh component.
            PetEntity := entity{}
            PetEntity.AddComponents(array{CreatePetMeshComponent(PetEntity)})
            SimRoot.AddEntities(array{PetEntity})

            # 3. Read the player's transform directly in Scene Graph (LUF) space.
            StartTransform := CharEntity.GetGlobalTransform()
            ScaleVec := vector3{Left := PetScale, Up := PetScale, Forward := PetScale}
            PetEntity.SetGlobalTransform(transform{
                Translation := StartTransform.Translation
                Rotation := StartTransform.Rotation
                Scale := ScaleVec
            })

            if (set ActivePets[Player] = PetEntity) {}
            spawn { FollowPlayerLoop(Player, PetEntity) }
            Print("Spawned Scene Graph pet!")

    # Swap `sphere{Entity := PetEntity}` with your own imported Static Mesh component!
    CreatePetMeshComponent(PetEntity : entity) : component =
        sphere{Entity := PetEntity}

    FollowPlayerLoop(Player : player, PetEntity : entity)<suspends> : void =
        TickSeconds : float = 0.05
        ScaleVec := vector3{Left := PetScale, Up := PetScale, Forward := PetScale}
        var ElapsedTime : float = 0.0

        loop:
            Sleep(TickSeconds)
            set ElapsedTime += TickSeconds

            # Stop the loop automatically if this pet was removed or replaced.
            if (CurrentPet := ActivePets[Player], CurrentPet = PetEntity):
                if (Character := Player.GetFortCharacter[], Character.IsActive[], CharEntity := Character.GetEntity[]):
                    CharTransform := CharEntity.GetGlobalTransform()
                    ForwardAxis := CharTransform.Rotation.GetForwardAxis()

                    # Flatten axes so looking up/down doesn't push the pet into the floor or sky.
                    FlatForward := vector3{Forward := ForwardAxis.Forward, Left := ForwardAxis.Left, Up := 0.0}
                    FlatLeft := vector3{Forward := -ForwardAxis.Left, Left := ForwardAxis.Forward, Up := 0.0}

                    # Gentle sine-wave bobbing motion.
                    Bob := 8.0 * Sin(ElapsedTime * 4.0)

                    TargetPos := CharTransform.Translation + (FlatForward * OffsetForward) + (FlatLeft * OffsetLeft) + vector3{Up := OffsetUp + Bob}

                    # Smoothly ease from current position toward target position.
                    CurrentPos := PetEntity.GetGlobalTransform().Translation
                    NextPos := CurrentPos + (TargetPos - CurrentPos) * EaseSpeed

                    # Match the player's facing yaw (+ optional offset).
                    CharYaw := CharTransform.Rotation.GetYawPitchRollDegrees()(0)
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
