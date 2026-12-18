using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/BasicShapes }
using { /Verse.org/SceneGraph }
using { /Verse.org/Simulation }
using { /Verse.org/SpatialMath }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# SCENE GRAPH HAULING CONTROLLER (PICK UP, CARRY & DELIVER ENTITIES)
# ============================================================================
# Spawns Scene Graph entities at pickup stations, carries them smoothly in
# front of the player (horizon-locked unit forward vector), and respawns them
# after delivery into `DeliveryZone`.
#
# UEFN Setup:
#   1. Enable Scene Graph in Project Settings (Experimental).
#   2. Add pickup stations to `PickupStations` (Button + SpawnLocation +
#      optional `OptionalRewardGranter`).
#   3. Place a Mutator Zone Device and assign `DeliveryZone`.
#   4. Optional: subscribe to `OnItemDelivered` in Verse to credit `RewardValue`.
# ============================================================================

sg_haul_delivered_info<public> := struct:
    Player<public> : player
    StationIndex<public> : int
    ItemName<public> : string
    RewardValue<public> : int

sg_haul_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:sg_haul_delivered_info) : void}

sg_haul_signal_handle<internal> := class(cancelable):
    Owner<public> : sg_haul_delivered_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

sg_haul_delivered_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []sg_haul_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:sg_haul_delivered_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := sg_haul_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        sg_haul_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : sg_haul_delivered_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []sg_haul_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

sg_pickup_station<public> := class<concrete>:
    @editable
    PickupButton<public> : button_device = button_device{}

    @editable
    SpawnLocation<public> : vector3 = vector3{Forward := 0.0, Left := 0.0, Up := 100.0}

    @editable
    ItemName<public> : string = "Crate"

    @editable
    RewardValue<public> : int = 50

    @editable
    OptionalRewardGranter<public> : ?item_granter_device = false

    var IsAvailable<internal> : logic = true
    var ActiveEntity<internal> : ?entity = false
    var HomeTransform<internal> : transform = transform{}

sg_pickup_listener<internal> := class:
    Controller : hauling_controller_scene_graph
    StationIndex : int

    OnButtonPressed(Agent : agent) : void =
        Controller.TryPickUpItem(Agent, StationIndex)

hauling_controller_scene_graph<public> := class(creative_device):

    @editable
    PickupStations : []sg_pickup_station = array{}

    @editable
    DeliveryZone : mutator_zone_device = mutator_zone_device{}

    @editable
    CarryForwardDistance : float = 140.0

    @editable
    CarryHeightOffset : float = 35.0

    @editable
    ItemScale : float = 0.55

    @editable
    CarryEaseSpeed : float = 0.35

    @editable
    RespawnDelaySeconds : float = 5.0

    @editable
    DebugLog : logic = false

    # Fired whenever a player delivers a carried Scene Graph entity into `DeliveryZone`.
    OnItemDelivered<public> : sg_haul_delivered_signal = sg_haul_delivered_signal{}

    var CarriedIndexByPlayer<private> : [player]int = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        for (Index -> Station : PickupStations):
            Listener := sg_pickup_listener{Controller := Self, StationIndex := Index}
            set Subscriptions += array{Station.PickupButton.InteractedWithEvent.Subscribe(Listener.OnButtonPressed)}
            SpawnStationEntity(Station)

        set Subscriptions += array{
            DeliveryZone.AgentEntersEvent.Subscribe(OnEnteredDeliveryZone),
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        for (Station : PickupStations):
            if (ItemEntity := Station.ActiveEntity?):
                ItemEntity.RemoveFromParent()
                set Station.ActiveEntity = false
        set CarriedIndexByPlayer = map{}
        OnItemDelivered.Clear()

    SpawnStationEntity<private>(Station : sg_pickup_station) : void =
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

    CreateItemMeshComponent<private>(ItemEntity : entity) : component =
        cube{Entity := ItemEntity}

    TryPickUpItem<public>(Agent : agent, StationIndex : int) : void =
        if (Player := player[Agent], Station := PickupStations[StationIndex]):
            if (not Station.IsAvailable?):
                return
            if (CarriedIndexByPlayer[Player]):
                return

            set Station.IsAvailable = false
            Station.PickupButton.Disable()
            if (set CarriedIndexByPlayer[Player] = StationIndex) {}
            if (DebugLog?):
                Print("[hauling_sg] Picked up {Station.ItemName}")
            spawn { CarryEntityLoop(Player, StationIndex) }

    CarryEntityLoop<private>(Player : player, StationIndex : int)<suspends> : void =
        TickSeconds : float = 0.05
        ScaleVec := vector3{Left := ItemScale, Up := ItemScale, Forward := ItemScale}
        SafeEase := Clamp(CarryEaseSpeed, 0.05, 1.0)

        loop:
            Sleep(TickSeconds)
            if (Station := PickupStations[StationIndex], CurrentIdx := CarriedIndexByPlayer[Player], CurrentIdx = StationIndex):
                if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[], CharEntity := Character.GetEntity[], ItemEntity := Station.ActiveEntity?):
                    CharTransform := CharEntity.GetGlobalTransform()
                    CharYaw := CharTransform.Rotation.GetYawPitchRollDegrees()(0)
                    YawOnlyRot := MakeRotationFromYawPitchRollDegrees(CharYaw, 0.0, 0.0)
                    FlatForward := YawOnlyRot.GetForwardAxis()

                    TargetPos := CharTransform.Translation + (FlatForward * CarryForwardDistance) + vector3{Up := CarryHeightOffset}
                    CurrentPos := ItemEntity.GetGlobalTransform().Translation
                    NextPos := CurrentPos + (TargetPos - CurrentPos) * SafeEase

                    ItemEntity.SetGlobalTransform(transform{
                        Translation := NextPos
                        Rotation := YawOnlyRot
                        Scale := ScaleVec
                    })
                else:
                    ReturnItemHome(Player, StationIndex)
                    break
            else:
                break

    OnEnteredDeliveryZone<private>(Agent : agent) : void =
        if (Player := player[Agent], StationIndex := CarriedIndexByPlayer[Player], Station := PickupStations[StationIndex]):
            RemoveCarrierEntry(Player)
            if (ItemEntity := Station.ActiveEntity?):
                ItemEntity.RemoveFromParent()
                set Station.ActiveEntity = false

            if (Granter := Station.OptionalRewardGranter?):
                Granter.GrantItem(Player)

            OnItemDelivered.Emit(sg_haul_delivered_info{
                Player := Player
                StationIndex := StationIndex
                ItemName := Station.ItemName
                RewardValue := Station.RewardValue
            })

            if (DebugLog?):
                Print("[hauling_sg] Delivered {Station.ItemName} (+{Station.RewardValue})")
            spawn { RespawnStationAfterDelay(StationIndex) }

    # Drops any entity currently carried by `Player` and returns it home.
    DropCarriedItem<public>(Player : player) : void =
        if (StationIndex := CarriedIndexByPlayer[Player]):
            ReturnItemHome(Player, StationIndex)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        DropCarriedItem(LeavingPlayer)

    ReturnItemHome<private>(Player : player, StationIndex : int) : void =
        RemoveCarrierEntry(Player)
        if (Station := PickupStations[StationIndex]):
            if (ItemEntity := Station.ActiveEntity?):
                ItemEntity.SetGlobalTransform(Station.HomeTransform)
            set Station.IsAvailable = true
            Station.PickupButton.Enable()

    RespawnStationAfterDelay<private>(StationIndex : int)<suspends> : void =
        Sleep(Max(0.1, RespawnDelaySeconds))
        if (Station := PickupStations[StationIndex]):
            SpawnStationEntity(Station)

    RemoveCarrierEntry<private>(PlayerToRemove : player) : void =
        var Updated : [player]int = map{}
        for (Key -> Val : CarriedIndexByPlayer, Key <> PlayerToRemove):
            if (set Updated[Key] = Val) {}
        set CarriedIndexByPlayer = Updated
