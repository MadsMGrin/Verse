using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Random }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# CRATE PICKUP SYSTEM V2 (SHARED / PER-PLAYER, WEIGHTED LOOT, KEYS & FX)
# ============================================================================
# Drop-in upgrade to the basic crate pickup system. Supports:
#   - GlobalShared (PvP / BR) or PerPlayer (open-world / RPG) claiming
#   - Optional weighted LootPool per crate (falls back to DefaultRewardGranter)
#   - Optional CostChecker Conditional Button for keycard / currency-locked crates
#   - Auto-snapped Beacon waypoints, visual Prop hiding, Audio/VFX & HUD feedback
#   - Independent global or per-player respawn timers + OnCrateOpened Verse signal
#
# UEFN Setup (2-minute plug-and-play):
#   1. Place `crate_pickup_v2_device` in your island and add entries to `Crates`.
#   2. Minimum per crate: assign `InteractButton` + `DefaultRewardGranter`
#      (or populate `LootPool` for weighted random rewards).
#   3. Optional: set `ClaimMode` (`GlobalShared` or `PerPlayer`), `RespawnDelaySeconds`,
#      `OptionalCostChecker`, `OptionalWaypoint`, `OptionalVisualProp`, Audio/VFX/HUD.
# ============================================================================

crate_claim_mode<public> := enum:
    # First player claims the crate; hides prop/waypoint until global respawn.
    GlobalShared
    # Each player can claim the crate independently on their own respawn timer.
    PerPlayer

crate_loot_entry<public> := class<concrete>:
    @editable
    ItemLabel<public> : string = "Loot"

    # Relative drop weight (higher = more common). Values <= 0 are skipped.
    @editable
    Weight<public> : float = 10.0

    @editable
    RewardGranter<public> : item_granter_device = item_granter_device{}

    @editable
    OptionalWinVfx<public> : ?vfx_spawner_device = false

    @editable
    OptionalWinAudio<public> : ?audio_player_device = false

crate_v2_entry<public> := class<concrete>:
    @editable
    CrateId<public> : string = "crate_1"

    @editable
    InteractButton<public> : button_device = button_device{}

    # Fallback reward used when `LootPool` is empty (enables 2-field setup).
    @editable
    DefaultRewardGranter<public> : ?item_granter_device = false

    # Optional weighted loot pool. If non-empty, picks 1 entry by Weight.
    @editable
    LootPool<public> : []crate_loot_entry = array{}

    @editable
    ClaimMode<public> : crate_claim_mode = crate_claim_mode.GlobalShared

    # Optional hidden Conditional Button ("Consume Key Items" = True) to lock this crate.
    @editable
    OptionalCostChecker<public> : ?conditional_button_device = false

    @editable
    OptionalWaypoint<public> : ?beacon_device = false

    @editable
    OptionalVisualProp<public> : ?creative_prop = false

    @editable
    OptionalOpenAudio<public> : ?audio_player_device = false

    @editable
    OptionalOpenVfx<public> : ?vfx_spawner_device = false

    # Shown when a player lacks the required key/items on `OptionalCostChecker`.
    @editable
    OptionalLockedHud<public> : ?hud_message_device = false

    # Shown in PerPlayer mode when a player tries to loot a crate they already claimed.
    @editable
    OptionalAlreadyLootedHud<public> : ?hud_message_device = false

    # Seconds before the crate becomes claimable again (0.0 = one-time claim).
    @editable
    RespawnDelaySeconds<public> : float = 0.0

    var IsGloballyClaimed<internal> : logic = false
    var GlobalRespawnGen<internal> : int = 0
    var ClaimedByPlayer<internal> : [player]logic = map{}
    var PlayerRespawnGen<internal> : [player]int = map{}

crate_v2_opened_info<public> := struct:
    Player<public> : player
    CrateIndex<public> : int
    CrateId<public> : string
    RewardLabel<public> : string
    LootIndex<public> : int

crate_v2_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:crate_v2_opened_info) : void}

crate_v2_signal_handle<internal> := class(cancelable):
    Owner<public> : crate_v2_opened_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

crate_v2_opened_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []crate_v2_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:crate_v2_opened_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := crate_v2_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        crate_v2_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : crate_v2_opened_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []crate_v2_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

crate_v2_button_listener<internal> := class:
    Controller : crate_pickup_v2_device
    CrateIndex : int

    OnInteracted(Agent : agent) : void =
        Controller.HandleCrateInteracted(Agent, CrateIndex)

crate_pickup_v2_device<public> := class(creative_device):

    @editable
    Crates : []crate_v2_entry = array{}

    # Auto-snaps each crate's `OptionalWaypoint` to its `InteractButton` location on start.
    @editable
    AutoSnapWaypoints : logic = true

    @editable
    DebugLog : logic = false

    # Fired whenever a player successfully opens any crate.
    OnCrateOpened<public> : crate_v2_opened_signal = crate_v2_opened_signal{}

    var Subscriptions<private> : []cancelable = array{}
    var CancelAllRespawnsEvent<private> : event() = event(){}

    OnBegin<override>()<suspends> : void =
        for (Index -> Crate : Crates):
            Listener := crate_v2_button_listener{Controller := Self, CrateIndex := Index}
            set Subscriptions += array{Crate.InteractButton.InteractedWithEvent.Subscribe(Listener.OnInteracted)}

            if (Beacon := Crate.OptionalWaypoint?):
                if (AutoSnapWaypoints?):
                    ButtonPos := Crate.InteractButton.GetTransform().Translation
                    if (Beacon.TeleportTo[ButtonPos, IdentityRotation()]) {}
                Beacon.Enable()

        set Subscriptions += array{
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

    OnEnd<override>() : void =
        CancelAllRespawnsEvent.Signal()
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        for (Crate : Crates):
            set Crate.IsGloballyClaimed = false
            set Crate.GlobalRespawnGen += 1
            set Crate.ClaimedByPlayer = map{}
            set Crate.PlayerRespawnGen = map{}
        OnCrateOpened.Clear()

    # Attempts to open `CrateIndex` for `Agent`. Returns true if reward was granted.
    TryOpenCrate<public>(Agent : agent, CrateIndex : int) : logic =
        if (Player := player[Agent], Player.IsActive[], Crate := Crates[CrateIndex]):
            # 1. Claim status check
            case (Crate.ClaimMode):
                crate_claim_mode.GlobalShared =>
                    if (Crate.IsGloballyClaimed?):
                        return false
                crate_claim_mode.PerPlayer =>
                    if (Already := Crate.ClaimedByPlayer[Player], Already?):
                        if (Hud := Crate.OptionalAlreadyLootedHud?):
                            Hud.Show(Agent)
                        if (DebugLog?):
                            Print("[crate_pickup_v2] '{Crate.CrateId}' already looted by player")
                        return false

            # 2. Optional cost/key validation BEFORE consuming or marking claimed
            if (Cost := Crate.OptionalCostChecker?):
                if (not Cost.HasAllItems[Agent]):
                    if (Hud := Crate.OptionalLockedHud?):
                        Hud.Show(Agent)
                    if (DebugLog?):
                        Print("[crate_pickup_v2] '{Crate.CrateId}' locked (missing key/cost)")
                    return false
                Cost.Activate(Agent)

            # 3. Mark claimed & update world state
            case (Crate.ClaimMode):
                crate_claim_mode.GlobalShared =>
                    set Crate.IsGloballyClaimed = true
                    set Crate.GlobalRespawnGen += 1
                    ExpectedGen := Crate.GlobalRespawnGen
                    Crate.InteractButton.Disable()
                    if (Beacon := Crate.OptionalWaypoint?):
                        Beacon.Disable()
                    if (Prop := Crate.OptionalVisualProp?, Prop.IsValid[]):
                        Prop.Hide()
                    if (Crate.RespawnDelaySeconds > 0.0):
                        spawn { RespawnGlobalCrate(CrateIndex, ExpectedGen) }
                crate_claim_mode.PerPlayer =>
                    if (set Crate.ClaimedByPlayer[Player] = true) {}
                    NextGen := (Crate.PlayerRespawnGen[Player] or 0) + 1
                    if (set Crate.PlayerRespawnGen[Player] = NextGen) {}
                    if (Crate.RespawnDelaySeconds > 0.0):
                        spawn { RespawnPlayerCrate(Player, CrateIndex, NextGen) }

            # 4. Roll & grant reward
            var RewardLabel : string = Crate.CrateId
            var LootIndex : int = -1
            if (Crate.LootPool.Length > 0):
                PickedIdx := PickWeightedLootIndex(Crate.LootPool)
                if (Loot := Crate.LootPool[PickedIdx]):
                    set LootIndex = PickedIdx
                    set RewardLabel = Loot.ItemLabel
                    Loot.RewardGranter.GrantItem(Agent)
                    if (WinVfx := Loot.OptionalWinVfx?):
                        WinVfx.Enable()
                        WinVfx.Restart()
                    if (WinAudio := Loot.OptionalWinAudio?):
                        WinAudio.Play(Agent)
            else if (DefaultGranter := Crate.DefaultRewardGranter?):
                DefaultGranter.GrantItem(Agent)

            # 5. Shared open FX
            if (OpenVfx := Crate.OptionalOpenVfx?):
                OpenVfx.Enable()
                OpenVfx.Restart()
            if (OpenAudio := Crate.OptionalOpenAudio?):
                OpenAudio.Play(Agent)

            OnCrateOpened.Emit(crate_v2_opened_info{
                Player := Player
                CrateIndex := CrateIndex
                CrateId := Crate.CrateId
                RewardLabel := RewardLabel
                LootIndex := LootIndex
            })
            if (DebugLog?):
                Print("[crate_pickup_v2] Opened '{Crate.CrateId}' -> '{RewardLabel}' (lootIdx={LootIndex})")
            return true
        return false

    # Returns true if `CrateIndex` is currently claimed (globally or for `ForPlayer` in PerPlayer mode).
    IsCrateClaimed<public>(CrateIndex : int, ?ForPlayer : ?player = false)<transacts> : logic =
        if (Crate := Crates[CrateIndex]):
            case (Crate.ClaimMode):
                crate_claim_mode.GlobalShared =>
                    return Crate.IsGloballyClaimed
                crate_claim_mode.PerPlayer =>
                    if (P := ForPlayer?):
                        return Crate.ClaimedByPlayer[P] or false
                    return false
        return false

    # Immediately resets a crate (both global and all per-player claims).
    ResetCrate<public>(CrateIndex : int) : void =
        if (Crate := Crates[CrateIndex]):
            set Crate.IsGloballyClaimed = false
            set Crate.GlobalRespawnGen += 1
            set Crate.ClaimedByPlayer = map{}
            set Crate.PlayerRespawnGen = map{}
            Crate.InteractButton.Enable()
            if (Beacon := Crate.OptionalWaypoint?):
                Beacon.Enable()
            if (Prop := Crate.OptionalVisualProp?, Prop.IsValid[]):
                Prop.Show()

    # Resets a single player's PerPlayer claim on `CrateIndex`.
    ResetPlayerCrate<public>(Player : player, CrateIndex : int) : void =
        if (Crate := Crates[CrateIndex]):
            NextGen := (Crate.PlayerRespawnGen[Player] or 0) + 1
            if (set Crate.PlayerRespawnGen[Player] = NextGen) {}
            RemovePlayerFromCrate(Player, Crate)

    # Immediately resets all configured crates.
    ResetAllCrates<public>() : void =
        for (Index -> Crate : Crates):
            ResetCrate(Index)

    HandleCrateInteracted<internal>(Agent : agent, CrateIndex : int) : void =
        TryOpenCrate(Agent, CrateIndex)

    RespawnGlobalCrate<private>(CrateIndex : int, ExpectedGen : int)<suspends> : void =
        if (Crate := Crates[CrateIndex]):
            var Canceled : logic = false
            race:
                Sleep(Max(0.1, Crate.RespawnDelaySeconds))
                block:
                    CancelAllRespawnsEvent.Await()
                    set Canceled = true
            if (not Canceled?, Crate.GlobalRespawnGen = ExpectedGen):
                set Crate.IsGloballyClaimed = false
                Crate.InteractButton.Enable()
                if (Beacon := Crate.OptionalWaypoint?):
                    Beacon.Enable()
                if (Prop := Crate.OptionalVisualProp?, Prop.IsValid[]):
                    Prop.Show()
                if (DebugLog?):
                    Print("[crate_pickup_v2] Respawned '{Crate.CrateId}' (global)")

    RespawnPlayerCrate<private>(Player : player, CrateIndex : int, ExpectedGen : int)<suspends> : void =
        if (Crate := Crates[CrateIndex]):
            var Canceled : logic = false
            race:
                Sleep(Max(0.1, Crate.RespawnDelaySeconds))
                block:
                    CancelAllRespawnsEvent.Await()
                    set Canceled = true
            if (not Canceled?, Player.IsActive[], CurrentGen := Crate.PlayerRespawnGen[Player], CurrentGen = ExpectedGen):
                RemovePlayerFromCrate(Player, Crate)
                if (DebugLog?):
                    Print("[crate_pickup_v2] Respawned '{Crate.CrateId}' for player")

    PickWeightedLootIndex<private>(Pool : []crate_loot_entry)<transacts> : int =
        if (Pool.Length <= 1):
            return 0
        var TotalWeight : float = 0.0
        var LastPositiveIdx : int = 0
        for (Idx -> Entry : Pool):
            if (Entry.Weight > 0.0):
                set TotalWeight += Entry.Weight
                set LastPositiveIdx = Idx
        if (TotalWeight <= 0.0):
            return GetRandomInt(0, Pool.Length - 1)

        Roll := GetRandomFloat(0.0, TotalWeight)
        var Running : float = 0.0
        for (Idx -> Entry : Pool):
            if (Entry.Weight > 0.0):
                set Running += Entry.Weight
                if (Roll < Running):
                    return Idx
        return LastPositiveIdx

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        for (Crate : Crates):
            RemovePlayerFromCrate(LeavingPlayer, Crate)
            var UpdatedGen : [player]int = map{}
            for (K -> V : Crate.PlayerRespawnGen, K <> LeavingPlayer):
                if (set UpdatedGen[K] = V) {}
            set Crate.PlayerRespawnGen = UpdatedGen

    RemovePlayerFromCrate<private>(Target : player, Crate : crate_v2_entry) : void =
        var Updated : [player]logic = map{}
        for (K -> V : Crate.ClaimedByPlayer, K <> Target):
            if (set Updated[K] = V) {}
        set Crate.ClaimedByPlayer = Updated
