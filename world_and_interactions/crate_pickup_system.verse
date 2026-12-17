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

crate_entry := class<concrete>:
    @editable
    InteractButton : button_device = button_device{}

    @editable
    RewardGranter : item_granter_device = item_granter_device{}

    @editable
    OptionalWaypoint : ?beacon_device = false

    @editable
    OptionalVisualProp : ?creative_prop = false

    @editable
    RespawnDelaySeconds : float = 0.0

    var IsClaimed : logic = false

crate_button_listener := class:
    Controller : crate_pickup_system_device
    CrateIndex : int

    OnInteracted(Agent : agent) : void =
        Controller.HandleCrateOpened(Agent, CrateIndex)

crate_pickup_system_device := class(creative_device):

    @editable
    Crates : []crate_entry = array{}

    @editable
    DebugLog : logic = false

    OnBegin<override>()<suspends> : void =
        for (Index -> Crate : Crates):
            Listener := crate_button_listener{Controller := Self, CrateIndex := Index}
            Crate.InteractButton.InteractedWithEvent.Subscribe(Listener.OnInteracted)

            if (Beacon := Crate.OptionalWaypoint?):
                ButtonPos := Crate.InteractButton.GetTransform().Translation
                if (Beacon.TeleportTo[ButtonPos, IdentityRotation()]) {}
                Beacon.Enable()

    HandleCrateOpened(Agent : agent, CrateIndex : int) : void =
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

            if (DebugLog?):
                Print("[crate_pickup_system] Crate #{CrateIndex} opened")

            if (Crate.RespawnDelaySeconds > 0.0):
                spawn { RespawnCrate(CrateIndex) }

    RespawnCrate(CrateIndex : int)<suspends> : void =
        if (Crate := Crates[CrateIndex]):
            Sleep(Crate.RespawnDelaySeconds)
            set Crate.IsClaimed = false
            Crate.InteractButton.Enable()
            if (Beacon := Crate.OptionalWaypoint?):
                Beacon.Enable()
            if (Prop := Crate.OptionalVisualProp?, Prop.IsValid[]):
                Prop.Show()
