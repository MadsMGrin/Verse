using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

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
# HAULING CONTROLLER (PICK UP, CARRY & DELIVER PROPS)
# ============================================================================
# Lets players pick up a placed Creative Prop, carry it smoothly in front of
# them, and deliver it into a drop-off zone for a reward (then respawns the
# prop back at its starting location).
#
# UEFN Setup:
#   1. Place one or more Building Props in your level (e.g. crates/barrels).
#      - Tip: Set each prop's Collision Preset to "NoCollision" (or small
#        collision) so it doesn't push the player while being carried.
#   2. Place a Button Device right next to each prop (set Interaction Text to
#      "Pick Up").
#   3. Place a Mutator Zone Device where players should deliver carried props
#      (e.g. a shredder, truck bed, or sell zone).
#   4. Place this Verse device in your level:
#      - Add entries to `HaulableItems` (pair each Prop with its PickupButton
#        and RewardValue).
#      - Assign your DeliveryZone Mutator Zone.
#      - Optionally assign a DropButton or an Accolades / Item Granter reward!
#
# Official Docs (Moving Props in Verse):
#   https://dev.epicgames.com/documentation/en-us/uefn/moving-props-in-verse
# ============================================================================

# One haulable prop + its pickup button, configured in the UEFN Details panel.
haulable_item := class<concrete>:
    @editable
    Prop : creative_prop = creative_prop{}

    @editable
    PickupButton : button_device = button_device{}

    @editable
    ItemName : string = "Crate"

    @editable
    RewardValue : int = 50

    # Runtime state (filled automatically on game start).
    var HomeTransform : transform = transform{}
    var Carrier : ?player = false
    var IsAvailable : logic = true

# Small helper so each PickupButton knows which item index it belongs to.
pickup_button_listener := class:
    Controller : hauling_controller
    ItemIndex : int

    OnButtonPressed(Agent : agent) : void =
        Controller.TryPickUpItem(Agent, ItemIndex)

hauling_controller := class(creative_device):

    # List of props players can pick up and haul.
    @editable
    HaulableItems : []haulable_item = array{}

    # Walk into this zone while carrying a prop to deliver it!
    @editable
    DeliveryZone : mutator_zone_device = mutator_zone_device{}

    # How far in front and above the player's center the carried prop floats (cm).
    @editable
    CarryForwardDistance : float = 150.0

    @editable
    CarryHeightOffset : float = 40.0

    # Seconds before a delivered prop respawns back at its home spot.
    @editable
    RespawnDelaySeconds : float = 5.0

    # Tracks which item index each player is currently carrying (1 item per player).
    var CarriedIndexByPlayer : [player]int = map{}

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Hauling Controller Started")

        # Save each prop's starting transform and wire its pickup button.
        for (Index -> Item : HaulableItems):
            if (Item.Prop.IsValid[]):
                set Item.HomeTransform = Item.Prop.GetTransform()
            Listener := pickup_button_listener{Controller := Self, ItemIndex := Index}
            Item.PickupButton.InteractedWithEvent.Subscribe(Listener.OnButtonPressed)

        # Listen for players entering the delivery zone or leaving the game.
        DeliveryZone.AgentEntersEvent.Subscribe(OnEnteredDeliveryZone)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)

    # Called when a player presses a prop's pickup button.
    TryPickUpItem(Agent : agent, ItemIndex : int) : void =
        if (Player := player[Agent], Item := HaulableItems[ItemIndex]):
            # Ignore if the item is already taken or the player is already carrying something.
            if (not Item.IsAvailable?):
                return
            if (CarriedIndexByPlayer[Player]):
                Print("You are already carrying an item!")
                return

            # Claim the item and disable its pickup button while carried.
            set Item.IsAvailable = false
            set Item.Carrier = option{Player}
            Item.PickupButton.Disable()
            if (set CarriedIndexByPlayer[Player] = ItemIndex) {}

            Print("Picked up {Item.ItemName}! Bring it to the delivery zone.")
            spawn { CarryLoop(Player, ItemIndex) }

    # Smoothly moves the carried prop in front of the player until delivered or dropped.
    CarryLoop(Player : player, ItemIndex : int)<suspends> : void =
        StepSeconds : float = 0.08
        loop:
            if (Item := HaulableItems[ItemIndex], CurrentIndex := CarriedIndexByPlayer[Player], CurrentIndex = ItemIndex):
                if (Character := Player.GetFortCharacter[], Character.IsActive[], Item.Prop.IsValid[]):
                    CharTransform := Character.GetTransform()
                    RawForward := CharTransform.Rotation.GetLocalForward()
                    FlatForward := vector3{X := RawForward.X, Y := RawForward.Y, Z := 0.0}

                    TargetPos := CharTransform.Translation + (FlatForward * CarryForwardDistance) + vector3{X := 0.0, Y := 0.0, Z := CarryHeightOffset}
                    TargetRot := CharTransform.Rotation

                    Item.Prop.MoveTo(TargetPos, TargetRot, StepSeconds)
                else:
                    # Player was eliminated — return the prop home automatically.
                    ReturnItemHome(Player, ItemIndex)
                    break
            else:
                break

    # Called when a player walks into the DeliveryZone.
    OnEnteredDeliveryZone(Agent : agent) : void =
        if (Player := player[Agent], ItemIndex := CarriedIndexByPlayer[Player], Item := HaulableItems[ItemIndex]):
            # Clear the player's carried state first so CarryLoop exits cleanly.
            RemoveCarrierEntry(Player)
            set Item.Carrier = false

            Print("Delivered {Item.ItemName} for +{Item.RewardValue}!")
            # Hook your own economy / score / granter call right here!

            # Hide the prop briefly, then respawn it at its home transform.
            spawn { RespawnItemAtHome(ItemIndex) }

    OnPlayerRemoved(Player : player) : void =
        if (ItemIndex := CarriedIndexByPlayer[Player]):
            ReturnItemHome(Player, ItemIndex)

    ReturnItemHome(Player : player, ItemIndex : int) : void =
        RemoveCarrierEntry(Player)
        if (Item := HaulableItems[ItemIndex]):
            set Item.Carrier = false
            if (Item.Prop.IsValid[], Item.Prop.TeleportTo[Item.HomeTransform.Translation, Item.HomeTransform.Rotation]) {}
            set Item.IsAvailable = true
            Item.PickupButton.Enable()

    RespawnItemAtHome(ItemIndex : int)<suspends> : void =
        if (Item := HaulableItems[ItemIndex]):
            if (Item.Prop.IsValid[]):
                Item.Prop.Hide()
            Sleep(RespawnDelaySeconds)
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
