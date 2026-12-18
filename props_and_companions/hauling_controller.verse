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
# movement on delivery, elimination, or disconnect without MoveTo/Teleport races.
#
# UEFN Setup:
#   1. For each haulable item, place a Creative Prop + a Button Device nearby
#      (and an optional `OptionalRewardGranter`).
#   2. Place a Mutator Zone Device as your `DeliveryZone`.
#   3. Place this device, populate `HaulableItems`, and assign `DeliveryZone`.
#   4. Optional: subscribe to `OnItemDelivered` in Verse to credit `RewardValue`.
# ============================================================================

haul_delivered_info<public> := struct:
    Player<public> : player
    ItemIndex<public> : int
    ItemName<public> : string
    RewardValue<public> : int

haul_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:haul_delivered_info) : void}

haul_signal_handle<internal> := class(cancelable):
    Owner<public> : haul_delivered_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

haul_delivered_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []haul_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:haul_delivered_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := haul_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        haul_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : haul_delivered_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []haul_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

haulable_item<public> := class<concrete>:
    @editable
    Prop<public> : creative_prop = creative_prop{}

    @editable
    PickupButton<public> : button_device = button_device{}

    @editable
    ItemName<public> : string = "Crate"

    @editable
    RewardValue<public> : int = 50

    @editable
    OptionalRewardGranter<public> : ?item_granter_device = false

    var HomeTransform<internal> : transform = transform{}
    var Carrier<internal> : ?player = false
    var IsAvailable<internal> : logic = true
    CancelCarryEvent<internal> : event() = event(){}

pickup_button_listener<internal> := class:
    Controller : hauling_controller
    ItemIndex : int

    OnButtonPressed(Agent : agent) : void =
        Controller.TryPickUpItem(Agent, ItemIndex)

hauling_controller<public> := class(creative_device):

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

    # Fired whenever a player delivers a carried prop into `DeliveryZone`.
    OnItemDelivered<public> : haul_delivered_signal = haul_delivered_signal{}

    var CarriedIndexByPlayer<private> : [player]int = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        for (Index -> Item : HaulableItems):
            if (Item.Prop.IsValid[]):
                set Item.HomeTransform = Item.Prop.GetTransform()
            Listener := pickup_button_listener{Controller := Self, ItemIndex := Index}
            set Subscriptions += array{Item.PickupButton.InteractedWithEvent.Subscribe(Listener.OnButtonPressed)}

        set Subscriptions += array{
            DeliveryZone.AgentEntersEvent.Subscribe(OnEnteredDeliveryZone),
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        for (Item : HaulableItems):
            Item.CancelCarryEvent.Signal()
            set Item.Carrier = false
        set CarriedIndexByPlayer = map{}
        OnItemDelivered.Clear()

    TryPickUpItem<public>(Agent : agent, ItemIndex : int) : void =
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

    CarryLoop<private>(Player : player, ItemIndex : int)<suspends> : void =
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

    OnEnteredDeliveryZone<private>(Agent : agent) : void =
        if (Player := player[Agent], ItemIndex := CarriedIndexByPlayer[Player], Item := HaulableItems[ItemIndex]):
            RemoveCarrierEntry(Player)
            set Item.Carrier = false
            Item.CancelCarryEvent.Signal()

            if (Granter := Item.OptionalRewardGranter?):
                Granter.GrantItem(Player)

            OnItemDelivered.Emit(haul_delivered_info{
                Player := Player
                ItemIndex := ItemIndex
                ItemName := Item.ItemName
                RewardValue := Item.RewardValue
            })

            if (DebugLog?):
                Print("[hauling_controller] Delivered {Item.ItemName} (+{Item.RewardValue})")

            spawn { RespawnItemAtHome(ItemIndex) }

    # Drops any item currently carried by `Player` and returns it home.
    DropCarriedItem<public>(Player : player) : void =
        if (ItemIndex := CarriedIndexByPlayer[Player]):
            ReturnItemHome(Player, ItemIndex)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        DropCarriedItem(LeavingPlayer)

    ReturnItemHome<private>(Player : player, ItemIndex : int) : void =
        RemoveCarrierEntry(Player)
        if (Item := HaulableItems[ItemIndex]):
            set Item.Carrier = false
            Item.CancelCarryEvent.Signal()
            spawn { ResetPropHomeDeferred(ItemIndex) }

    # Yields one frame so any in-flight `MoveTo` cancels cleanly before `TeleportTo`.
    ResetPropHomeDeferred<private>(ItemIndex : int)<suspends> : void =
        Sleep(0.0)
        if (Item := HaulableItems[ItemIndex]):
            if (Item.Prop.IsValid[], Item.Prop.TeleportTo[Item.HomeTransform.Translation, Item.HomeTransform.Rotation]) {}
            set Item.IsAvailable = true
            Item.PickupButton.Enable()

    RespawnItemAtHome<private>(ItemIndex : int)<suspends> : void =
        Sleep(0.0)
        if (Item := HaulableItems[ItemIndex]):
            if (Item.Prop.IsValid[]):
                Item.Prop.Hide()
            Sleep(Max(0.1, RespawnDelaySeconds))
            if (Item.Prop.IsValid[]):
                if (Item.Prop.TeleportTo[Item.HomeTransform.Translation, Item.HomeTransform.Rotation]) {}
                Item.Prop.Show()
            set Item.IsAvailable = true
            Item.PickupButton.Enable()

    RemoveCarrierEntry<private>(PlayerToRemove : player) : void =
        var Updated : [player]int = map{}
        for (Key -> Val : CarriedIndexByPlayer, Key <> PlayerToRemove):
            if (set Updated[Key] = Val) {}
        set CarriedIndexByPlayer = Updated
