using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PAY-TO-UNLOCK AREA GATE (PERSISTENT, PER-PLAYER, NO DOUBLE-CHARGE)
# ============================================================================
# Locks areas behind per-player Barrier Devices. Once a player pays to unlock
# a gate, it unlocks ONLY for them (stays blocked for others) and persists
# across sessions. Checks unlock status BEFORE deducting currency so returning
# players can never be charged twice.
#
# UEFN Setup (per gate in `AreaGates`):
#   1. Place a Barrier Device across the entrance -> assign `GateBarrier`.
#   2. Place a Button Device next to the gate -> assign `InteractButton`.
#   3. Place a Conditional Button Device (hidden out of reach, "Consume Key
#      Items" = True, set your Gold/Item cost) -> assign `CostChecker`.
#   4. Set a unique `GateId` string per gate (e.g. "zone_forest", "zone_cave").
# ============================================================================

area_unlock_save := class<final><persistable>:
    UnlockedGates : [string]int = map{}

CopyAreaUnlockSave<constructor>(Old : area_unlock_save)<transacts> := area_unlock_save:
    UnlockedGates := Old.UnlockedGates

var AreaUnlockStorage : weak_map(player, area_unlock_save) = map{}

unlockable_gate := class<concrete>:
    @editable
    GateId : string = "zone_2"

    @editable
    AreaName : string = "Forest Zone"

    @editable
    GateBarrier : barrier_device = barrier_device{}

    @editable
    InteractButton : button_device = button_device{}

    # Hidden Conditional Button holding the required currency/key items.
    @editable
    CostChecker : conditional_button_device = conditional_button_device{}

    @editable
    OptionalInsufficientHud : ?hud_message_device = false

gate_button_listener := class:
    Controller : area_unlock_gate_device
    GateIndex : int

    OnButtonPressed(Agent : agent) : void =
        Controller.HandleGateInteract(Agent, GateIndex)

area_unlock_gate_device := class(creative_device):

    @editable
    AreaGates : []unlockable_gate = array{}

    @editable
    DebugLog : logic = false

    OnBegin<override>()<suspends> : void =
        for (Index -> Gate : AreaGates):
            Listener := gate_button_listener{Controller := Self, GateIndex := Index}
            Gate.InteractButton.InteractedWithEvent.Subscribe(Listener.OnButtonPressed)

        for (Player : GetPlayspace().GetPlayers()):
            RestorePlayerUnlocks(Player)
        GetPlayspace().PlayerAddedEvent().Subscribe(RestorePlayerUnlocks)

    RestorePlayerUnlocks(Player : player) : void =
        Save := AreaUnlockStorage[Player] or area_unlock_save{}
        for (Gate : AreaGates):
            if ((Save.UnlockedGates[Gate.GateId] or 0) = 1):
                Gate.GateBarrier.AddToIgnoreList(Player)

    HandleGateInteract(Agent : agent, GateIndex : int) : void =
        if (Player := player[Agent], Player.IsActive[], Gate := AreaGates[GateIndex]):
            Save := AreaUnlockStorage[Player] or area_unlock_save{}

            # Already unlocked -> re-apply pass-through without charging again!
            if ((Save.UnlockedGates[Gate.GateId] or 0) = 1):
                Gate.GateBarrier.AddToIgnoreList(Player)
                if (DebugLog?):
                    Print("[area_unlock_gate] {Gate.AreaName} already unlocked")
                return

            # Verify items BEFORE activating/consuming.
            if (Gate.CostChecker.HasAllItems[Agent]):
                Gate.CostChecker.Activate(Agent)
                Gate.GateBarrier.AddToIgnoreList(Player)

                UpdatedMap := ConcatenateMaps(Save.UnlockedGates, map{Gate.GateId => 1})
                UpdatedSave := area_unlock_save:
                    UnlockedGates := UpdatedMap
                    CopyAreaUnlockSave<constructor>(Save)

                if (set AreaUnlockStorage[Player] = UpdatedSave) {}
                if (DebugLog?):
                    Print("[area_unlock_gate] Unlocked {Gate.AreaName}")
            else:
                if (Hud := Gate.OptionalInsufficientHud?):
                    Hud.Show(Agent)
                if (DebugLog?):
                    Print("[area_unlock_gate] Not enough items for {Gate.AreaName}")
