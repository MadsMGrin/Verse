using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# CRATE / LOOT PICKUP SYSTEM (WITH WAYPOINT & OPTIONAL RESPAWN)
# ============================================================================
# Self-contained loot crate system: snaps each crate's Beacon waypoint to its
# interaction button, grants the configured Item Granter reward on pickup, hides
# the crate/waypoint, and optionally respawns it after `RespawnDelaySeconds`.
#
# UEFN Setup:
#   1. Place this device and add entries to `Crates`.
#   2. For each crate, assign a Button Device, Item Granter, optional Beacon,
#      and optional visual Prop.
#   3. Set `RespawnDelaySeconds > 0.0` for respawning crates (0.0 = one-time).
# ============================================================================

crate_opened_info<public> := struct:
    Agent<public> : agent
    CrateIndex<public> : int

crate_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:crate_opened_info) : void}

crate_signal_handle<internal> := class(cancelable):
    Owner<public> : crate_opened_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

crate_opened_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []crate_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:crate_opened_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := crate_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        crate_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : crate_opened_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []crate_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

crate_entry<public> := class<concrete>:
    @editable
    InteractButton<public> : button_device = button_device{}

    @editable
    RewardGranter<public> : item_granter_device = item_granter_device{}

    @editable
    OptionalWaypoint<public> : ?beacon_device = false

    @editable
    OptionalVisualProp<public> : ?creative_prop = false

    @editable
    RespawnDelaySeconds<public> : float = 0.0

    var IsClaimed<internal> : logic = false

crate_button_listener<internal> := class:
    Controller : crate_pickup_system_device
    CrateIndex : int

    OnInteracted(Agent : agent) : void =
        Controller.HandleCrateOpened(Agent, CrateIndex)

crate_pickup_system_device<public> := class(creative_device):

    @editable
    Crates : []crate_entry = array{}

    @editable
    DebugLog : logic = false

    # Fired whenever a crate is opened by an agent.
    OnCrateOpened<public> : crate_opened_signal = crate_opened_signal{}

    var Subscriptions<private> : []cancelable = array{}
    var CancelRespawnsEvent<private> : event() = event(){}

    OnBegin<override>()<suspends> : void =
        for (Index -> Crate : Crates):
            Listener := crate_button_listener{Controller := Self, CrateIndex := Index}
            set Subscriptions += array{Crate.InteractButton.InteractedWithEvent.Subscribe(Listener.OnInteracted)}

            if (Beacon := Crate.OptionalWaypoint?):
                ButtonPos := Crate.InteractButton.GetTransform().Translation
                if (Beacon.TeleportTo[ButtonPos, IdentityRotation()]) {}
                Beacon.Enable()

    OnEnd<override>() : void =
        CancelRespawnsEvent.Signal()
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        OnCrateOpened.Clear()

    # Programmatically resets a single crate back to available immediately.
    ResetCrate<public>(CrateIndex : int) : void =
        if (Crate := Crates[CrateIndex]):
            set Crate.IsClaimed = false
            Crate.InteractButton.Enable()
            if (Beacon := Crate.OptionalWaypoint?):
                Beacon.Enable()
            if (Prop := Crate.OptionalVisualProp?, Prop.IsValid[]):
                Prop.Show()

    HandleCrateOpened<internal>(Agent : agent, CrateIndex : int) : void =
        if (Crate := Crates[CrateIndex]):
            if (Crate.IsClaimed?):
                return
            set Crate.IsClaimed = true
            Crate.RewardGranter.GrantItem(Agent)
            Crate.InteractButton.Disable()

            if (Beacon := Crate.OptionalWaypoint?):
                Beacon.Disable()
            if (Prop := Crate.OptionalVisualProp?, Prop.IsValid[]):
                Prop.Hide()

            OnCrateOpened.Emit(crate_opened_info{Agent := Agent, CrateIndex := CrateIndex})
            if (DebugLog?):
                Print("[crate_pickup_system] Crate #{CrateIndex} opened")

            if (Crate.RespawnDelaySeconds > 0.0):
                spawn { RespawnCrate(CrateIndex) }

    RespawnCrate<private>(CrateIndex : int)<suspends> : void =
        if (Crate := Crates[CrateIndex]):
            var Canceled : logic = false
            race:
                Sleep(Crate.RespawnDelaySeconds)
                block:
                    CancelRespawnsEvent.Await()
                    set Canceled = true
            if (not Canceled?):
                ResetCrate(CrateIndex)
