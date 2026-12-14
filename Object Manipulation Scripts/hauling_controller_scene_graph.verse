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
# HAULING CONTROLLER (SCENE GRAPH VERSION — PICK UP, CARRY & DELIVER ENTITIES)
# ============================================================================
# Same pick-up / carry / deliver gameplay loop as hauling_controller.verse,
# built with Scene Graph entities instead of pre-placed Building Props!
#
# Why Scene Graph instead of Creative Props?
#   - You don't need to pre-place and track Building Props — entities are
#     spawned and removed cleanly at runtime in pure Verse.
#   - Smooth 20Hz lerp in front of the player via entity.SetGlobalTransform()
#     (no MoveTo jitter or prop collision snagging).
#
# HOW TO USE A CUSTOM MESH / PREFAB INSTEAD OF THE DEFAULT CUBE:
#   1. Import your 3D prop mesh (.fbx / .glb) into your UEFN Content Browser.
#   2. Build Verse Code once — UEFN automatically generates a Scene Graph mesh
#      component class named after your Static Mesh asset (in Assets.digest.verse).
#   3. In CreateItemMeshComponent() below, replace:
#          cube{Entity := ItemEntity}
#      with your generated mesh component, e.g.:
#          MyProps.SM_WoodenCrate{Entity := ItemEntity}
#   4. Or create a Scene Graph Prefab (Content Browser -> Right Click -> Entity
#      Prefab Definition), add your mesh/light/VFX components inside it, and
#      instantiate that prefab class directly instead of a bare `entity{}`.
#
# UEFN Setup:
#   1. Place one or more Button Devices where you want haulable crates to spawn
#      (set Interaction Text to "Pick Up").
#   2. Place a Mutator Zone Device where players deliver carried items
#      (e.g. a shredder, truck bed, or sell zone).
#   3. Place this Verse device in your level:
#      - Add entries to `PickupStations` (assign each PickupButton, ItemName,
#        and RewardValue).
#      - Assign your DeliveryZone Mutator Zone.
#
# Official Epic Documentation (Scene Graph & Entities/Components):
#   - Scene Graph Overview:
#     https://dev.epicgames.com/documentation/en-us/uefn/scene-graph-in-unreal-editor-for-fortnite
#   - Working with Entities and Components:
#     https://dev.epicgames.com/documentation/en-us/uefn/working-with-entities-and-components-in-unreal-editor-for-fortnite
#   - Creating Prefabs in Scene Graph:
#     https://dev.epicgames.com/documentation/en-us/uefn/prefabs-and-prefab-instances-in-unreal-editor-for-fortnite
# ============================================================================

# One pickup station configured in the UEFN Details panel.
sg_pickup_station := class<concrete>:
    @editable
    PickupButton : button_device = button_device{}

    # Where the crate entity spawns in Scene Graph coordinates (Forward, Left, Up in cm).
    # Place this right above or next to your PickupButton.
    @editable
    SpawnLocation : vector3 = vector3{Forward := 0.0, Left := 0.0, Up := 100.0}

    @editable
    ItemName : string = "Crate"

    @editable
    RewardValue : int = 50

    # Runtime state.
    var IsAvailable : logic = true
    var ActiveEntity : ?entity = false
    var HomeTransform : transform = transform{}

# Small helper so each PickupButton knows which station index it belongs to.
sg_pickup_listener := class:
    Controller : hauling_controller_scene_graph
    StationIndex : int

    OnButtonPressed(Agent : agent) : void =
        Controller.TryPickUpItem(Agent, StationIndex)

hauling_controller_scene_graph := class(creative_device):

    # List of pickup stations where Scene Graph items spawn.
    @editable
    PickupStations : []sg_pickup_station = array{}

    # Walk into this zone while carrying an item to deliver it!
    @editable
    DeliveryZone : mutator_zone_device = mutator_zone_device{}

    # How far in front and above the player the carried entity floats (cm).
    @editable
    CarryForwardDistance : float = 140.0

    @editable
    CarryHeightOffset : float = 35.0

    # Uniform scale of the spawned Scene Graph crate entity.
    @editable
    ItemScale : float = 0.55

    # How fast the carried entity eases to the carry point (0.0 to 1.0).
    @editable
    CarryEaseSpeed : float = 0.35

    # Seconds before a delivered item respawns at its pickup station.
    @editable
    RespawnDelaySeconds : float = 5.0

    # Tracks which station index each player is currently carrying (1 item per player).
    var CarriedIndexByPlayer : [player]int = map{}

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Hauling Controller (Scene Graph) Started")

        # Wire every pickup button and spawn its initial Scene Graph crate entity.
        for (Index -> Station : PickupStations):
            Listener := sg_pickup_listener{Controller := Self, StationIndex := Index}
            Station.PickupButton.InteractedWithEvent.Subscribe(Listener.OnButtonPressed)
            SpawnStationEntity(Station)

        DeliveryZone.AgentEntersEvent.Subscribe(OnEnteredDeliveryZone)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)

    # Spawns a Scene Graph entity at the station's SpawnLocation.
    SpawnStationEntity(Station : sg_pickup_station) : void =
        if (SimRoot := GetSimulationEntity[]):
            ScaleVec := vector3{Left := ItemScale, Up := ItemScale, Forward := ItemScale}

            SpawnTransform := transform{
                Translation := Station.SpawnLocation
                Rotation := IdentityRotation()
                Scale := ScaleVec
            }

            ItemEntity := entity{}
            ItemEntity.AddComponents(array{CreateItemMeshComponent(ItemEntity)})
            SimRoot.AddEntities(array{ItemEntity})
            ItemEntity.SetGlobalTransform(SpawnTransform)

            set Station.HomeTransform = SpawnTransform
            set Station.ActiveEntity = option{ItemEntity}
            set Station.IsAvailable = true
            Station.PickupButton.Enable()

    # Swap `cube{Entity := ItemEntity}` with your own imported Static Mesh component!
    CreateItemMeshComponent(ItemEntity : entity) : component =
        cube{Entity := ItemEntity}

    # Called when a player interacts with a station's PickupButton.
    TryPickUpItem(Agent : agent, StationIndex : int) : void =
        if (Player := player[Agent], Station := PickupStations[StationIndex]):
            if (not Station.IsAvailable?):
                return
            if (CarriedIndexByPlayer[Player]):
                Print("You are already carrying an item!")
                return

            # Claim the item and disable its button while carried.
            set Station.IsAvailable = false
            Station.PickupButton.Disable()
            if (set CarriedIndexByPlayer[Player] = StationIndex) {}

            Print("Picked up {Station.ItemName}! Bring it to the delivery zone.")
            spawn { CarryEntityLoop(Player, StationIndex) }

    # Smoothly eases the Scene Graph entity in front of the player every tick.
    CarryEntityLoop(Player : player, StationIndex : int)<suspends> : void =
        TickSeconds : float = 0.05
        ScaleVec := vector3{Left := ItemScale, Up := ItemScale, Forward := ItemScale}

        loop:
            Sleep(TickSeconds)

            if (Station := PickupStations[StationIndex], CurrentIdx := CarriedIndexByPlayer[Player], CurrentIdx = StationIndex):
                if (Character := Player.GetFortCharacter[], Character.IsActive[], CharEntity := Character.GetEntity[], ItemEntity := Station.ActiveEntity?):
                    CharTransform := CharEntity.GetGlobalTransform()
                    ForwardAxis := CharTransform.Rotation.GetForwardAxis()
                    FlatForward := vector3{Forward := ForwardAxis.Forward, Left := ForwardAxis.Left, Up := 0.0}

                    TargetPos := CharTransform.Translation + (FlatForward * CarryForwardDistance) + vector3{Up := CarryHeightOffset}
                    CurrentPos := ItemEntity.GetGlobalTransform().Translation
                    NextPos := CurrentPos + (TargetPos - CurrentPos) * CarryEaseSpeed

                    CharYaw := CharTransform.Rotation.GetYawPitchRollDegrees()(0)
                    NextRot := MakeRotationFromYawPitchRollDegrees(CharYaw, 0.0, 0.0)

                    ItemEntity.SetGlobalTransform(transform{
                        Translation := NextPos
                        Rotation := NextRot
                        Scale := ScaleVec
                    })
                else:
                    # Player was eliminated — snap the entity back home.
                    ReturnItemHome(Player, StationIndex)
                    break
            else:
                break

    # Called when a player walks into the DeliveryZone while carrying an item.
    OnEnteredDeliveryZone(Agent : agent) : void =
        if (Player := player[Agent], StationIndex := CarriedIndexByPlayer[Player], Station := PickupStations[StationIndex]):
            RemoveCarrierEntry(Player)

            # Remove the delivered Scene Graph entity from the world.
            if (ItemEntity := Station.ActiveEntity?):
                ItemEntity.RemoveFromParent()
                set Station.ActiveEntity = false

            Print("Delivered {Station.ItemName} for +{Station.RewardValue}!")
            # Hook your own economy / score / toast call right here!

            spawn { RespawnStationAfterDelay(StationIndex) }

    OnPlayerRemoved(Player : player) : void =
        if (StationIndex := CarriedIndexByPlayer[Player]):
            ReturnItemHome(Player, StationIndex)

    ReturnItemHome(Player : player, StationIndex : int) : void =
        RemoveCarrierEntry(Player)
        if (Station := PickupStations[StationIndex]):
            if (ItemEntity := Station.ActiveEntity?):
                ItemEntity.SetGlobalTransform(Station.HomeTransform)
            set Station.IsAvailable = true
            Station.PickupButton.Enable()

    RespawnStationAfterDelay(StationIndex : int)<suspends> : void =
        Sleep(RespawnDelaySeconds)
        if (Station := PickupStations[StationIndex]):
            SpawnStationEntity(Station)

    RemoveCarrierEntry(PlayerToRemove : player) : void =
        var Updated : [player]int = map{}
        for (Key -> Val : CarriedIndexByPlayer, Key <> PlayerToRemove):
            if (set Updated[Key] = Val) {}
        set CarriedIndexByPlayer = Updated
