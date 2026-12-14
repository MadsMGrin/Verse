using { /Fortnite.com/Devices }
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
# PAY-TO-UNLOCK AREA GATE (PER-PLAYER BARRIER + PERSISTENT SAVE)
# ============================================================================
# Lets players pay currency (e.g. Gold via a Conditional Button) to permanently
# unlock a Barrier Device for THEMSELVES — while keeping the area locked for
# players who haven't bought it yet!
#
# Unlocks are saved with Verse Persistence, so returning players automatically
# walk right through every area they've already purchased.
#
# UEFN Setup:
#   1. Place a Barrier Device blocking the entrance to your new area.
#   2. Place a Conditional Button Device right in front of the barrier:
#      - Set "Key Items Required" to your currency item (e.g. Gold) and set
#        the cost (e.g. 500).
#      - Enable "Consume Key Items" so the currency is deducted on purchase.
#   3. Place this Verse device in your level and add an entry to `AreaGates`:
#      - Give each gate a UNIQUE `GateId` (e.g. "zone_forest", "zone_volcano").
#      - Wire its `GateBarrier` and `PurchaseButton`.
#
# Official Epic Documentation:
#   - Barrier Device:
#     https://dev.epicgames.com/documentation/en-us/fortnite-creative/using-barrier-devices-in-fortnite-creative
#   - Using Persistable Data in Verse:
#     https://dev.epicgames.com/documentation/en-us/uefn/using-persistable-data-in-verse
# ============================================================================

# Persistable save storing which GateIds each player has permanently unlocked.
area_unlock_save := class<final><persistable>:
    # Map of GateId -> 1 (unlocked).
    UnlockedGates : [string]int = map{}

CopyAreaUnlockSave<constructor>(Old : area_unlock_save)<transacts> := area_unlock_save:
    UnlockedGates := Old.UnlockedGates

var AreaUnlockStorage : weak_map(player, area_unlock_save) = map{}

# One unlockable gate configured in the UEFN Details panel.
unlockable_gate := class<concrete>:
    # Unique string ID saved to persistence (never duplicate IDs across gates!).
    @editable
    GateId : string = "zone_2"

    @editable
    AreaName : string = "Forest Zone"

    # Blocks players who haven't unlocked this gate yet.
    @editable
    GateBarrier : barrier_device = barrier_device{}

    # Handles currency check & deduction in UEFN natively!
    @editable
    PurchaseButton : conditional_button_device = conditional_button_device{}

# Small helper so each Conditional Button knows which gate index it belongs to.
gate_purchase_listener := class:
    Controller : area_unlock_gate_device
    GateIndex : int

    OnActivated(Agent : agent) : void =
        Controller.HandleGatePurchased(Agent, GateIndex)

area_unlock_gate_device := class(creative_device):

    # Add as many pay-to-unlock gates as your island needs.
    @editable
    AreaGates : []unlockable_gate = array{}

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Pay-to-Unlock Area Gate Script Started")

        # Subscribe every gate's purchase button.
        for (Index -> Gate : AreaGates):
            Listener := gate_purchase_listener{Controller := Self, GateIndex := Index}
            Gate.PurchaseButton.ActivatedEvent.Subscribe(Listener.OnActivated)

        # Restore previously unlocked gates for players already in the session and late joiners.
        for (Player : GetPlayspace().GetPlayers()):
            RestorePlayerUnlocks(Player)
        GetPlayspace().PlayerAddedEvent().Subscribe(RestorePlayerUnlocks)

    # Re-applies Barrier ignore permissions for all gates a returning player already owns.
    RestorePlayerUnlocks(Player : player) : void =
        Save := AreaUnlockStorage[Player] or area_unlock_save{}
        for (Gate : AreaGates):
            if ((Save.UnlockedGates[Gate.GateId] or 0) = 1):
                Gate.GateBarrier.AddToIgnoreList(Player)

    # Called when a player pays the cost on a gate's Conditional Button.
    HandleGatePurchased(Agent : agent, GateIndex : int) : void =
        if (Player := player[Agent], Gate := AreaGates[GateIndex]):
            Save := AreaUnlockStorage[Player] or area_unlock_save{}

            # Already unlocked? Just make sure they can pass through.
            if ((Save.UnlockedGates[Gate.GateId] or 0) = 1):
                Gate.GateBarrier.AddToIgnoreList(Player)
                Print("You already unlocked {Gate.AreaName}!")
                return

            # Grant barrier pass-through for THIS player only (stays locked for others).
            Gate.GateBarrier.AddToIgnoreList(Player)

            # Save the unlock permanently to Verse Persistence.
            UpdatedMap := ConcatenateMaps(Save.UnlockedGates, map{Gate.GateId => 1})
            UpdatedSave := area_unlock_save:
                UnlockedGates := UpdatedMap
                CopyAreaUnlockSave<constructor>(Save)

            if (Player.IsActive[], set AreaUnlockStorage[Player] = UpdatedSave) {}
            Print("Unlocked {Gate.AreaName}! You can now walk right through.")
