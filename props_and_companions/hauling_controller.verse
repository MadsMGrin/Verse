using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PROP HAULING CONTROLLER (PICK UP, CARRY & DELIVER)
# ============================================================================
# Players pick up Creative Props, carry them smoothly in front of themselves
# (horizon-locked so looking up/down never pulls the prop into the camera),
# and deliver them into a Delivery Zone for rewards. Cleanly cancels in-flight
# movement on delivery, elimination, or disconnect.
#
# UEFN Setup:
#   1. For each haulable item, place a Creative Prop + a Button Device nearby.
#   2. Place a Mutator Zone Device as your `DeliveryZone`.
#   3. Place this device, populate `HaulableItems`, and assign `DeliveryZone`.
# ============================================================================

haulable_item := class<concrete>:
    @editable
    Prop : creative_prop = creative_prop{}

    @editable
    PickupButton : button_device = button_device{}

    @editable
    ItemName : string = "Crate"

    @editable
    RewardValue : int = 50

    var HomeTransform : transform = transform{}
    var Carrier : ?player = false
    var IsAvailable : logic = true
    CancelCarryEvent : event() = event(){}

pickup_button_listener := class:
    Controller : hauling_controller
    ItemIndex : int

    OnButtonPressed(Agent : agent) : void =
        Controller.TryPickUpItem(Agent, ItemIndex)

hauling_controller := class(creative_device):

    @editable
    HaulableItems : []haulable_item = array{}

    @editable
    DeliveryZone : mutator_zone_device = mutator_zone_device{}

    @editable
    CarryForwardDistance : float = 150.0

    @editable
    CarryHeightOffset : float = 40.0

    @editable
    RespawnDelaySeconds : float = 5.0

    @editable
    DebugLog : logic = false

    var CarriedIndexByPlayer : [player]int = map{}

    OnBegin<override>()<suspends> : void =
        for (Index -> Item : HaulableItems):
            if (Item.Prop.IsValid[]):
                set Item.HomeTransform = Item.Prop.GetTransform()
            Listener := pickup_button_listener{Controller := Self, ItemIndex := Index}
            Item.PickupButton.InteractedWithEvent.Subscribe(Listener.OnButtonPressed)

        DeliveryZone.AgentEntersEvent.Subscribe(OnEnteredDeliveryZone)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)

    TryPickUpItem(Agent : agent, ItemIndex : int) : void =
        if (Player := player[Agent], Item := HaulableItems[ItemIndex]):
            if (not Item.IsAvailable?):
                return
            if (CarriedIndexByPlayer[Player]):
                return

            set Item.IsAvailable = false
            set Item.Carrier = option{Player}
            Item.PickupButton.Disable()
            if (set CarriedIndexByPlayer[Player] = ItemIndex) {}
            if (DebugLog?):
                Print("[hauling_controller] Picked up {Item.ItemName}")
            spawn { CarryLoop(Player, ItemIndex) }

    CarryLoop(Player : player, ItemIndex : int)<suspends> : void =
        StepSeconds : float = 0.08
        if (Item := HaulableItems[ItemIndex]):
            race:
                Item.CancelCarryEvent.Await()
                loop:
                    if (CurrentIndex := CarriedIndexByPlayer[Player], CurrentIndex = ItemIndex):
                        if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[], Item.Prop.IsValid[]):
                            CharTransform := Character.GetTransform()
                            YawDeg := CharTransform.Rotation.GetYawPitchRollDegrees()[0] or 0.0
                            YawOnlyRot := MakeRotationFromYawPitchRollDegrees(YawDeg, 0.0, 0.0)
                            FlatForward := YawOnlyRot.GetLocalForward()

                            TargetPos := CharTransform.Translation + (FlatForward * CarryForwardDistance) + vector3{X := 0.0, Y := 0.0, Z := CarryHeightOffset}
                            Item.Prop.MoveTo(TargetPos, YawOnlyRot, StepSeconds)
                        else:
                            ReturnItemHome(Player, ItemIndex)
                            break
                    else:
                        break

    OnEnteredDeliveryZone(Agent : agent) : void =
        if (Player := player[Agent], ItemIndex := CarriedIndexByPlayer[Player], Item := HaulableItems[ItemIndex]):
            RemoveCarrierEntry(Player)
            set Item.Carrier = false
            Item.CancelCarryEvent.Signal()

            if (DebugLog?):
                Print("[hauling_controller] Delivered {Item.ItemName} (+{Item.RewardValue})")
            # Hook your own economy / score / item granter call here!

            spawn { RespawnItemAtHome(ItemIndex) }

    OnPlayerRemoved(LeavingPlayer : player) : void =
        if (ItemIndex := CarriedIndexByPlayer[LeavingPlayer]):
            ReturnItemHome(LeavingPlayer, ItemIndex)

    ReturnItemHome(Player : player, ItemIndex : int) : void =
        RemoveCarrierEntry(Player)
        if (Item := HaulableItems[ItemIndex]):
            set Item.Carrier = false
            Item.CancelCarryEvent.Signal()
            if (Item.Prop.IsValid[], Item.Prop.TeleportTo[Item.HomeTransform.Translation, Item.HomeTransform.Rotation]) {}
            set Item.IsAvailable = true
            Item.PickupButton.Enable()

    RespawnItemAtHome(ItemIndex : int)<suspends> : void =
        if (Item := HaulableItems[ItemIndex]):
            if (Item.Prop.IsValid[]):
                Item.Prop.Hide()
            Sleep(Max(0.1, RespawnDelaySeconds))
            if (Item.Prop.IsValid[]):
                if (Item.Prop.TeleportTo[Item.HomeTransform.Translation, Item.HomeTransform.Rotation]) {}
                Item.Prop.Show()
            set Item.IsAvailable = true
            Item.PickupButton.Enable()

    RemoveCarrierEntry(PlayerToRemove : player) : void =
        var Updated : [player]int = map{}
        for (Key -> Val : CarriedIndexByPlayer, Key <> PlayerToRemove):
            if (set Updated[Key] = Val) {}
        set CarriedIndexByPlayer = Updated
