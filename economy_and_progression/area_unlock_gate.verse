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

gate_unlocked_info<public> := struct:
    Player<public> : player
    GateId<public> : string
    AreaName<public> : string

gate_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:gate_unlocked_info) : void}

gate_signal_handle<internal> := class(cancelable):
    Owner<public> : gate_unlocked_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

gate_unlocked_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []gate_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:gate_unlocked_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := gate_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        gate_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : gate_unlocked_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []gate_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

unlockable_gate<public> := class<concrete>:
    @editable
    GateId<public> : string = "zone_2"

    @editable
    AreaName<public> : string = "Forest Zone"

    @editable
    GateBarrier<public> : barrier_device = barrier_device{}

    @editable
    InteractButton<public> : button_device = button_device{}

    # Hidden Conditional Button holding the required currency/key items.
    @editable
    CostChecker<public> : conditional_button_device = conditional_button_device{}

    @editable
    OptionalInsufficientHud<public> : ?hud_message_device = false

gate_button_listener<internal> := class:
    Controller : area_unlock_gate_device
    GateIndex : int

    OnButtonPressed(Agent : agent) : void =
        Controller.HandleGateInteract(Agent, GateIndex)

area_unlock_gate_device<public> := class(creative_device):

    @editable
    AreaGates : []unlockable_gate = array{}

    @editable
    DebugLog : logic = false

    # Fired whenever a player unlocks a gate for the first time.
    OnGateUnlocked<public> : gate_unlocked_signal = gate_unlocked_signal{}

    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        for (Index -> Gate : AreaGates):
            Listener := gate_button_listener{Controller := Self, GateIndex := Index}
            set Subscriptions += array{Gate.InteractButton.InteractedWithEvent.Subscribe(Listener.OnButtonPressed)}

        Playspace := GetPlayspace()
        for (Player : Playspace.GetPlayers()):
            RestorePlayerUnlocks(Player)
        set Subscriptions += array{Playspace.PlayerAddedEvent().Subscribe(RestorePlayerUnlocks)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        OnGateUnlocked.Clear()

    # Returns true if `Player` has already unlocked `GateId`.
    HasUnlockedGate<public>(Player : player, GateId : string)<transacts> : logic =
        if (Player.IsActive[], Save := AreaUnlockStorage[Player], (Save.UnlockedGates[GateId] or 0) = 1):
            return true
        return false

    # Programmatically unlocks `GateId` for `Player` without charging items.
    UnlockGate<public>(Player : player, GateId : string) : logic =
        if (not Player.IsActive[]):
            return false
        for (Gate : AreaGates, Gate.GateId = GateId):
            Save := AreaUnlockStorage[Player] or area_unlock_save{}
            Gate.GateBarrier.AddToIgnoreList(Player)
            if ((Save.UnlockedGates[GateId] or 0) = 1):
                return true
            UpdatedMap := ConcatenateMaps(Save.UnlockedGates, map{GateId => 1})
            UpdatedSave := area_unlock_save:
                UnlockedGates := UpdatedMap
                CopyAreaUnlockSave<constructor>(Save)
            if (set AreaUnlockStorage[Player] = UpdatedSave) {}
            OnGateUnlocked.Emit(gate_unlocked_info{Player := Player, GateId := Gate.GateId, AreaName := Gate.AreaName})
            return true
        return false

    RestorePlayerUnlocks<private>(Player : player) : void =
        if (not Player.IsActive[]):
            return
        Save := AreaUnlockStorage[Player] or area_unlock_save{}
        for (Gate : AreaGates):
            if ((Save.UnlockedGates[Gate.GateId] or 0) = 1):
                Gate.GateBarrier.AddToIgnoreList(Player)

    HandleGateInteract<internal>(Agent : agent, GateIndex : int) : void =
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
                OnGateUnlocked.Emit(gate_unlocked_info{Player := Player, GateId := Gate.GateId, AreaName := Gate.AreaName})
                if (DebugLog?):
                    Print("[area_unlock_gate] Unlocked {Gate.AreaName}")
            else:
                if (Hud := Gate.OptionalInsufficientHud?):
                    Hud.Show(Agent)
                if (DebugLog?):
                    Print("[area_unlock_gate] Not enough items for {Gate.AreaName}")
