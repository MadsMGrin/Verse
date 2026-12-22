using { /Fortnite.com/Devices }
using { /Fortnite.com/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Colors }
using { /Verse.org/Random }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# MYSTERY BOX / GACHA / EGG HATCHER SYSTEM
# ============================================================================
# Plug-and-play Mystery Box / Pet Egg Hatcher / Loot Crate spinner:
#   - Supports N independent boxes in one controller (`Boxes`)
#   - Optional cost/currency validation via hidden Conditional Button
#   - Animated box prop shake & pop via `MoveTo` (returns cleanly to home)
#   - Weighted drop table + exponential Luck scaling + per-player Pity guarantee
#   - Built-in zero-UMG suspense spinner & color-coded rarity reveal banner
#   - Per-drop VFX, Audio, Trigger, and `OnBoxOpened` Verse signal
#
# UEFN Setup (2-minute plug-and-play):
#   1. Place `mystery_box_system_device` and add 1+ entries to `Boxes`.
#   2. Per box, assign `InteractButton`, optional `OptionalBoxProp` & `OptionalCostChecker`,
#      and add 2+ entries to `Drops` (ordered Common -> Rarest for Luck & Pity).
#   3. Tune `SpinDurationSeconds`, `LuckMultiplier`, and `PityThreshold` — done!
# ============================================================================

mystery_drop_entry<public> := class<concrete>:
    @editable
    ItemName<public> : string = "Reward"

    @editable
    RarityLabel<public> : string = "Common"

    @editable
    RarityColor<public> : color = NamedColors.White

    # Relative drop weight (higher = more common). Order array Common -> Rarest for Luck & Pity.
    @editable
    Weight<public> : float = 50.0

    @editable
    RewardGranter<public> : item_granter_device = item_granter_device{}

    @editable
    OptionalWinVfx<public> : ?vfx_spawner_device = false

    @editable
    OptionalWinAudio<public> : ?audio_player_device = false

    @editable
    OptionalWinTrigger<public> : ?trigger_device = false

mystery_box_entry<public> := class<concrete>:
    @editable
    BoxId<public> : string = "mystery_box_1"

    @editable
    BoxName<public> : string = "Mystery Box"

    @editable
    InteractButton<public> : button_device = button_device{}

    # Optional hidden Conditional Button ("Consume Key Items" = True) for box cost.
    @editable
    OptionalCostChecker<public> : ?conditional_button_device = false

    # Optional prop that shakes & hops during the roll animation.
    @editable
    OptionalBoxProp<public> : ?creative_prop = false

    @editable
    OptionalSpinAudio<public> : ?audio_player_device = false

    @editable
    OptionalInsufficientHud<public> : ?hud_message_device = false

    # Ordered from most common (index 0) to rarest (last index).
    @editable
    Drops<public> : []mystery_drop_entry = array{}

    # Suspense roll animation duration in seconds (0.0 = instant reveal).
    @editable
    SpinDurationSeconds<public> : float = 2.0

    @editable
    CooldownSeconds<public> : float = 1.0

    # Exponential boost to rarer tiers (0.0 = raw weights; 0.25 = +25% per rarity tier).
    @editable
    LuckMultiplier<public> : float = 0.0

    # Guarantees the rarest tier (last entry in `Drops`) on the Nth roll after N-1 consecutive misses (0 = disabled).
    @editable
    PityThreshold<public> : int = 0

    # Prevents two players from spinning the same physical box simultaneously.
    @editable
    LockBoxWhileSpinning<public> : logic = true

    # Runtime state
    var IsBusy<internal> : logic = false
    var HomeTransform<internal> : transform = transform{}
    var HasHomeTransform<internal> : logic = false
    var PityMissesByPlayer<internal> : [player]int = map{}
    var ReadyAtByPlayer<internal> : [player]float = map{}

mystery_box_opened_info<public> := struct:
    Player<public> : player
    BoxIndex<public> : int
    BoxId<public> : string
    DropIndex<public> : int
    ItemName<public> : string
    RarityLabel<public> : string
    WasPity<public> : logic

mystery_box_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:mystery_box_opened_info) : void}

mystery_box_signal_handle<internal> := class(cancelable):
    Owner<public> : mystery_box_opened_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

mystery_box_opened_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []mystery_box_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:mystery_box_opened_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := mystery_box_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        mystery_box_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : mystery_box_opened_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []mystery_box_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

mystery_box_button_listener<internal> := class:
    Controller : mystery_box_system_device
    BoxIndex : int

    OnInteracted(Agent : agent) : void =
        Controller.HandleBoxInteracted(Agent, BoxIndex)

MysteryMessage<localizes>(Text : string) : message = "{Text}"

mystery_reveal_hud<internal> := class:
    RootCanvas : canvas
    AccentBar : color_block
    HeaderLabel : text_block
    ItemLabel : text_block

    Update(Header : string, ItemText : string, Accent : color) : void =
        HeaderLabel.SetText(MysteryMessage(Header))
        ItemLabel.SetText(MysteryMessage(ItemText))
        ItemLabel.SetTextColor(Accent)
        AccentBar.SetColor(Accent)

mystery_box_system_device<public> := class(creative_device):

    @editable
    Boxes : []mystery_box_entry = array{}

    # Shows a built-in zero-UMG suspense spinner & color-coded rarity reveal banner.
    @editable
    ShowRevealHud : logic = true

    @editable
    RevealHoldSeconds : float = 2.5

    @editable
    DebugLog : logic = false

    # Fired when a box finishes rolling and grants the winning reward.
    OnBoxOpened<public> : mystery_box_opened_signal = mystery_box_opened_signal{}

    var ActiveHuds<private> : [player]mystery_reveal_hud = map{}
    var HudGenByPlayer<private> : [player]int = map{}
    var Subscriptions<private> : []cancelable = array{}
    var CancelAllSpinsEvent<private> : event() = event(){}

    OnBegin<override>()<suspends> : void =
        for (Idx -> Box : Boxes):
            if (Prop := Box.OptionalBoxProp?, Prop.IsValid[]):
                set Box.HomeTransform = Prop.GetTransform()
                set Box.HasHomeTransform = true
            Listener := mystery_box_button_listener{Controller := Self, BoxIndex := Idx}
            set Subscriptions += array{Box.InteractButton.InteractedWithEvent.Subscribe(Listener.OnInteracted)}

        set Subscriptions += array{
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

    OnEnd<override>() : void =
        CancelAllSpinsEvent.Signal()
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        for (Box : Boxes):
            set Box.IsBusy = false
            set Box.PityMissesByPlayer = map{}
            set Box.ReadyAtByPlayer = map{}
        for (Player -> Hud : ActiveHuds):
            if (Player.IsActive[], PlayerUI := GetPlayerUI[Player]):
                PlayerUI.RemoveWidget(Hud.RootCanvas)
        set ActiveHuds = map{}
        set HudGenByPlayer = map{}
        OnBoxOpened.Clear()

    # Attempts to open `BoxIndex` for `Agent`. Returns true if the roll started.
    TryOpenBox<public>(Agent : agent, BoxIndex : int) : logic =
        if (Player := player[Agent], Player.IsActive[], Box := Boxes[BoxIndex]):
            if (Box.Drops.Length = 0):
                if (DebugLog?):
                    Print("[mystery_box] '{Box.BoxId}' has no Drops configured")
                return false

            if (Box.LockBoxWhileSpinning?, Box.IsBusy?):
                return false

            Now := GetSimulationElapsedTime()
            ReadyAt := Box.ReadyAtByPlayer[Player] or 0.0
            if (Now < ReadyAt):
                return false

            # Validate cost BEFORE consuming or locking
            if (Cost := Box.OptionalCostChecker?):
                if (not Cost.HasAllItems[Agent]):
                    if (Hud := Box.OptionalInsufficientHud?):
                        Hud.Show(Agent)
                    if (DebugLog?):
                        Print("[mystery_box] '{Box.BoxId}' insufficient funds/items")
                    return false
                Cost.Activate(Agent)

            if (set Box.ReadyAtByPlayer[Player] = Now + Max(0.0, Box.CooldownSeconds) + Max(0.0, Box.SpinDurationSeconds)) {}
            if (Box.LockBoxWhileSpinning?):
                set Box.IsBusy = true
                Box.InteractButton.Disable()

            spawn { RunBoxRoll(Player, BoxIndex) }
            return true
        return false

    # Returns true while `BoxIndex` is mid-spin.
    IsBoxBusy<public>(BoxIndex : int)<transacts> : logic =
        if (Box := Boxes[BoxIndex]):
            return Box.IsBusy
        return false

    # Returns `Player`'s current consecutive non-rarest miss count on `BoxIndex`.
    GetPlayerPityMisses<public>(Player : player, BoxIndex : int)<transacts> : int =
        if (Box := Boxes[BoxIndex]):
            return Box.PityMissesByPlayer[Player] or 0
        return 0

    # Resets `Player`'s pity counter on `BoxIndex` back to 0.
    ResetPlayerPity<public>(Player : player, BoxIndex : int) : void =
        if (Box := Boxes[BoxIndex]):
            if (set Box.PityMissesByPlayer[Player] = 0) {}

    HandleBoxInteracted<internal>(Agent : agent, BoxIndex : int) : void =
        TryOpenBox(Agent, BoxIndex)

    RunBoxRoll<private>(Player : player, BoxIndex : int)<suspends> : void =
        if (Box := Boxes[BoxIndex]):
            if (SpinAudio := Box.OptionalSpinAudio?):
                SpinAudio.Play(Player)

            var Canceled : logic = false
            SpinSec := Max(0.0, Box.SpinDurationSeconds)

            if (SpinSec > 0.0):
                race:
                    block:
                        CancelAllSpinsEvent.Await()
                        set Canceled = true
                    AnimateSpin(Player, Box, SpinSec)

            # Snap box prop cleanly back to home transform
            if (Box.HasHomeTransform?, Prop := Box.OptionalBoxProp?, Prop.IsValid[]):
                Sleep(0.0)
                if (Prop.TeleportTo[Box.HomeTransform.Translation, Box.HomeTransform.Rotation]) {}

            if (not Canceled?, Player.IsActive[]):
                # Compute roll with Luck + Pity guarantee
                RarestIndex := Box.Drops.Length - 1
                CurrentMisses := Box.PityMissesByPlayer[Player] or 0
                WasPity : logic =
                    if (Box.PityThreshold > 0 and CurrentMisses >= Box.PityThreshold - 1):
                        true
                    else:
                        false

                WinningIdx : int =
                    if (WasPity?):
                        RarestIndex
                    else:
                        RollDropIndex(Box.Drops, Box.LuckMultiplier)

                NextMisses := if (WinningIdx = RarestIndex) then 0 else CurrentMisses + 1
                if (set Box.PityMissesByPlayer[Player] = NextMisses) {}

                if (WinDrop := Box.Drops[WinningIdx]):
                    WinDrop.RewardGranter.GrantItem(Player)
                    if (WinVfx := WinDrop.OptionalWinVfx?):
                        WinVfx.Enable()
                        WinVfx.Restart()
                    if (WinAudio := WinDrop.OptionalWinAudio?):
                        WinAudio.Play(Player)
                    if (WinTrig := WinDrop.OptionalWinTrigger?):
                        WinTrig.Trigger(Player)

                    if (ShowRevealHud?):
                        PityTag := if (WasPity?) then " (PITY!)" else ""
                        ShowPlayerHud(Player, "{WinDrop.RarityLabel}!{PityTag}", WinDrop.ItemName, WinDrop.RarityColor, Max(0.5, RevealHoldSeconds))

                    OnBoxOpened.Emit(mystery_box_opened_info{
                        Player := Player
                        BoxIndex := BoxIndex
                        BoxId := Box.BoxId
                        DropIndex := WinningIdx
                        ItemName := WinDrop.ItemName
                        RarityLabel := WinDrop.RarityLabel
                        WasPity := WasPity
                    })
                    if (DebugLog?):
                        Print("[mystery_box] '{Box.BoxId}' won [{WinDrop.RarityLabel}] {WinDrop.ItemName} (idx={WinningIdx})")

            if (Box.LockBoxWhileSpinning?):
                set Box.IsBusy = false
                Box.InteractButton.Enable()

    AnimateSpin<private>(Player : player, Box : mystery_box_entry, Duration : float)<suspends> : void =
        StepSec : float = 0.14
        Steps := Max(1, Floor[Duration / StepSec] or 1)
        for (Step := 0..Steps - 1):
            if (not Player.IsActive[]):
                return
            if (ShowRevealHud?, Preview := Box.Drops[Mod[Step, Box.Drops.Length] or 0]):
                ShowPlayerHud(Player, "Opening {Box.BoxName}...", "[{Preview.RarityLabel}] {Preview.ItemName}", Preview.RarityColor, 0.0)

            if (Box.HasHomeTransform?, Prop := Box.OptionalBoxProp?, Prop.IsValid[]):
                Sign : float = if ((Mod[Step, 2] or 0) = 0) then 1.0 else -1.0
                HopZ : float = if (Step = Steps - 1) then 35.0 else 12.0
                TargetPos := Box.HomeTransform.Translation + vector3{X := 0.0, Y := 0.0, Z := HopZ}
                TargetRot := Box.HomeTransform.Rotation.ApplyYaw(DegreesToRadians(Sign * 12.0))
                Prop.MoveTo(TargetPos, TargetRot, StepSec)
            else:
                Sleep(StepSec)

    RollDropIndex<private>(Drops : []mystery_drop_entry, Luck : float)<transacts> : int =
        if (Drops.Length <= 1):
            return 0
        SafeLuck := Max(0.0, Luck)
        var TotalWeight : float = 0.0
        var LastPositiveIdx : int = 0
        var Weights : []float = array{}

        for (TierIdx -> Entry : Drops):
            Boosted := if (Entry.Weight > 0.0) then Entry.Weight * Pow(1.0 + SafeLuck, TierIdx * 1.0) else 0.0
            set Weights += array{Boosted}
            if (Boosted > 0.0):
                set TotalWeight += Boosted
                set LastPositiveIdx = TierIdx

        if (TotalWeight <= 0.0):
            return GetRandomInt(0, Drops.Length - 1)

        Roll := GetRandomFloat(0.0, TotalWeight)
        var Running : float = 0.0
        for (Idx -> W : Weights):
            if (W > 0.0):
                set Running += W
                if (Roll < Running):
                    return Idx
        return LastPositiveIdx

    ShowPlayerHud<private>(Player : player, Header : string, ItemText : string, Accent : color, AutoHideSeconds : float) : void =
        if (not Player.IsActive[]):
            return
        Hud := GetOrCreateHud(Player)
        if (ValidHud := Hud?):
            ValidHud.Update(Header, ItemText, Accent)
            NextGen := (HudGenByPlayer[Player] or 0) + 1
            if (set HudGenByPlayer[Player] = NextGen) {}
            if (AutoHideSeconds > 0.0):
                spawn { AutoHideHud(Player, NextGen, AutoHideSeconds) }

    AutoHideHud<private>(Player : player, ExpectedGen : int, Delay : float)<suspends> : void =
        var Canceled : logic = false
        race:
            Sleep(Delay)
            block:
                CancelAllSpinsEvent.Await()
                set Canceled = true
        if (not Canceled?, CurrentGen := HudGenByPlayer[Player], CurrentGen = ExpectedGen):
            RemovePlayerHud(Player)

    GetOrCreateHud<private>(Player : player) : ?mystery_reveal_hud =
        if (Existing := ActiveHuds[Player]):
            return option{Existing}
        if (Player.IsActive[], PlayerUI := GetPlayerUI[Player]):
            AccentBar := color_block{
                DefaultColor := NamedColors.Gold
                DefaultDesiredSize := vector2{X := 360.0, Y := 6.0}
            }
            HeaderLabel := text_block{
                DefaultText := MysteryMessage("Opening...")
                DefaultTextColor := NamedColors.LightGray
                DefaultShadowOffset := option{vector2{X := 1.0, Y := 1.0}}
                DefaultShadowColor := NamedColors.Black
            }
            ItemLabel := text_block{
                DefaultText := MysteryMessage("...")
                DefaultTextColor := NamedColors.White
                DefaultShadowOffset := option{vector2{X := 1.5, Y := 1.5}}
                DefaultShadowColor := NamedColors.Black
            }
            Bg := color_block{
                DefaultColor := MakeColorFromSRGB(0.07, 0.08, 0.12)
                DefaultOpacity := 0.90
            }
            Col := stack_box:
                Orientation := orientation.Vertical
                Slots := array:
                    stack_box_slot{Widget := AccentBar, HorizontalAlignment := horizontal_alignment.Fill}
                    stack_box_slot{Widget := HeaderLabel, HorizontalAlignment := horizontal_alignment.Center, Padding := margin{Top := 8.0, Left := 16.0, Right := 16.0}}
                    stack_box_slot{Widget := ItemLabel, HorizontalAlignment := horizontal_alignment.Center, Padding := margin{Top := 4.0, Bottom := 10.0, Left := 16.0, Right := 16.0}}

            Card := overlay:
                Slots := array:
                    overlay_slot{Widget := Bg, HorizontalAlignment := horizontal_alignment.Fill, VerticalAlignment := vertical_alignment.Fill}
                    overlay_slot{Widget := Col, HorizontalAlignment := horizontal_alignment.Center}

            RootCanvas := canvas:
                Slots := array:
                    canvas_slot:
                        Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.22}, Maximum := vector2{X := 0.5, Y := 0.22}}
                        Alignment := vector2{X := 0.5, Y := 0.5}
                        Offsets := margin{Left := 0.0, Top := 0.0, Right := 0.0, Bottom := 0.0}
                        SizeToContent := true
                        Widget := Card

            PlayerUI.AddWidget(RootCanvas)
            Created := mystery_reveal_hud{RootCanvas := RootCanvas, AccentBar := AccentBar, HeaderLabel := HeaderLabel, ItemLabel := ItemLabel}
            if (set ActiveHuds[Player] = Created) {}
            return option{Created}
        return false

    RemovePlayerHud<private>(Player : player) : void =
        if (Hud := ActiveHuds[Player], Player.IsActive[], PlayerUI := GetPlayerUI[Player]):
            PlayerUI.RemoveWidget(Hud.RootCanvas)
        var Remaining : [player]mystery_reveal_hud = map{}
        for (K -> V : ActiveHuds, K <> Player):
            if (set Remaining[K] = V) {}
        set ActiveHuds = Remaining

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        RemovePlayerHud(LeavingPlayer)
        var RemGen : [player]int = map{}
        for (K -> V : HudGenByPlayer, K <> LeavingPlayer):
            if (set RemGen[K] = V) {}
        set HudGenByPlayer = RemGen

        for (Box : Boxes):
            var RemPity : [player]int = map{}
            for (K -> V : Box.PityMissesByPlayer, K <> LeavingPlayer):
                if (set RemPity[K] = V) {}
            set Box.PityMissesByPlayer = RemPity

            var RemReady : [player]float = map{}
            for (K -> V : Box.ReadyAtByPlayer, K <> LeavingPlayer):
                if (set RemReady[K] = V) {}
            set Box.ReadyAtByPlayer = RemReady
