using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Fortnite.com/Game }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# FREEZE ON HIT ABILITY
# ============================================================================
# When a player holding the key item (configured on `FreezeItemDetector`)
# damages another player, the victim is frozen in stasis for `FreezeDurationSeconds`.
# Re-hitting an already-frozen target cleanly extends their freeze timer instead
# of releasing them early.
#
# UEFN Setup:
#   1. Place a Conditional Button holding the weapon/item that grants freeze
#      (set "Key Items" to that item; does NOT need to be interactable).
#   2. Optional: assign `ActivationButtons`, `FreezeClass`, `DefaultClass`,
#      `FreezeTimer` (set "Applies To: Triggering Player"), and `FreezeHud`.
#   3. Place this device and wire the references below.
# ============================================================================

freeze_event_info<public> := struct:
    Victim<public> : player
    Attacker<public> : ?player = false
    DurationSeconds<public> : float

freeze_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:freeze_event_info) : void}

freeze_signal_handle<internal> := class(cancelable):
    Owner<public> : freeze_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

freeze_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []freeze_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:freeze_event_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := freeze_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        freeze_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : freeze_event_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []freeze_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    Clear<internal>()<transacts> : void =
        set Entries = array{}

freeze_on_hit_device<public> := class(creative_device):

    @editable
    FreezeItemDetector : conditional_button_device = conditional_button_device{}

    @editable
    FreezeDurationSeconds : float = 3.0

    @editable
    ActivationButtons : []conditional_button_device = array{}

    @editable
    FreezeClass : ?class_and_team_selector_device = false

    @editable
    DefaultClass : ?class_and_team_selector_device = false

    @editable
    FreezeTimer : ?timer_device = false

    @editable
    FreezeHud : ?hud_message_device = false

    @editable
    DebugLog : logic = false

    # Fired whenever a player is frozen in stasis.
    OnPlayerFrozen<public> : freeze_signal = freeze_signal{}

    # Keyed by `player` (not `fort_character`) so disconnect cleanup never misses.
    var FreezeGeneration<private> : [player]int = map{}
    var FrozenState<private> : [player]logic = map{}
    var PlayerSubscriptions<private> : [player][]cancelable = map{}
    var DeviceSubscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        Playspace := GetPlayspace()
        for (Player : Playspace.GetPlayers()):
            SubscribePlayer(Player)
        set DeviceSubscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(SubscribePlayer),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

        for (Button : ActivationButtons):
            set DeviceSubscriptions += array{Button.ActivatedEvent.Subscribe(OnFreezeAbilityActivated)}

        if (Timer := FreezeTimer?):
            set DeviceSubscriptions += array{Timer.SuccessEvent.Subscribe(OnFreezeAbilityExpired)}

    OnEnd<override>() : void =
        for (Sub : DeviceSubscriptions):
            Sub.Cancel()
        set DeviceSubscriptions = array{}

        for (Player -> Subs : PlayerSubscriptions):
            for (Sub : Subs):
                Sub.Cancel()
            if (IsFrozen := FrozenState[Player], IsFrozen?, Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[]):
                Character.ReleaseFromStasis()

        set PlayerSubscriptions = map{}
        set FreezeGeneration = map{}
        set FrozenState = map{}
        OnPlayerFrozen.Clear()

    # Returns true if `Player` is currently frozen by this device.
    IsPlayerFrozen<public>(Player : player)<transacts> : logic =
        FrozenState[Player] or false

    # Programmatically freezes `Player` for `Duration` seconds (or default `FreezeDurationSeconds`).
    FreezePlayer<public>(Player : player, ?Duration : ?float = false, ?Attacker : ?player = false) : void =
        if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[]):
            SafeDuration := Max(0.1, if (Override := Duration?) then Override else FreezeDurationSeconds)
            NextGen := (FreezeGeneration[Player] or 0) + 1
            if (set FreezeGeneration[Player] = NextGen) {}
            if (set FrozenState[Player] = true) {}
            OnPlayerFrozen.Emit(freeze_event_info{Victim := Player, Attacker := Attacker, DurationSeconds := SafeDuration})
            spawn { ApplyFreeze(Player, Character, NextGen, SafeDuration) }

    # Immediately releases `Player` from stasis if currently frozen.
    UnfreezePlayer<public>(Player : player) : void =
        NextGen := (FreezeGeneration[Player] or 0) + 1
        if (set FreezeGeneration[Player] = NextGen) {}
        if (set FrozenState[Player] = false) {}
        if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[]):
            Character.ReleaseFromStasis()

    SubscribePlayer<private>(Player : player) : void =
        if (PlayerSubscriptions[Player]):
            return
        if (Character := Player.GetFortCharacter[]):
            Subs := array{
                Character.DamagedEvent().Subscribe(OnCharacterDamaged),
                Character.DamagedShieldEvent().Subscribe(OnCharacterDamaged)
            }
            if (set PlayerSubscriptions[Player] = Subs) {}
        else:
            spawn { WaitAndSubscribePlayer(Player) }

    WaitAndSubscribePlayer<private>(Player : player)<suspends> : void =
        for (Attempt := 0..25):
            Sleep(0.2)
            if (not Player.IsActive[]):
                return
            if (PlayerSubscriptions[Player]):
                return
            if (Character := Player.GetFortCharacter[]):
                Subs := array{
                    Character.DamagedEvent().Subscribe(OnCharacterDamaged),
                    Character.DamagedShieldEvent().Subscribe(OnCharacterDamaged)
                }
                if (set PlayerSubscriptions[Player] = Subs) {}
                return

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        if (Subs := PlayerSubscriptions[LeavingPlayer]):
            for (Sub : Subs):
                Sub.Cancel()

        var UpdatedSubs : [player][]cancelable = map{}
        for (Key -> Val : PlayerSubscriptions, Key <> LeavingPlayer):
            if (set UpdatedSubs[Key] = Val) {}
        set PlayerSubscriptions = UpdatedSubs

        var UpdatedGen : [player]int = map{}
        for (Key -> Val : FreezeGeneration, Key <> LeavingPlayer):
            if (set UpdatedGen[Key] = Val) {}
        set FreezeGeneration = UpdatedGen

        var UpdatedFrozen : [player]logic = map{}
        for (Key -> Val : FrozenState, Key <> LeavingPlayer):
            if (set UpdatedFrozen[Key] = Val) {}
        set FrozenState = UpdatedFrozen

    OnFreezeAbilityActivated<private>(Agent : agent) : void =
        if (Selector := FreezeClass?):
            Selector.ChangeClass(Agent)
        if (Hud := FreezeHud?):
            Hud.Show(Agent)
        if (Timer := FreezeTimer?):
            Timer.Start(Agent)

    OnFreezeAbilityExpired<private>(MaybeAgent : ?agent) : void =
        if (Agent := MaybeAgent?, Selector := DefaultClass?):
            Selector.ChangeClass(Agent)

    OnCharacterDamaged<private>(DamageResult : damage_result) : void =
        if:
            DamageResult.Amount > 0.0
            Instigator := DamageResult.Instigator?
            AttackerAgent := Instigator.GetInstigatorAgent[]
            FreezeItemDetector.IsHoldingItem[AttackerAgent]
            Target := fort_character[DamageResult.Target]
            Target.IsActive[]
            TargetAgent := Target.GetAgent[]
            TargetAgent <> AttackerAgent
            TargetPlayer := player[TargetAgent]
        then:
            MaybeAttacker : ?player = if (AP := player[AttackerAgent]) then option{AP} else false
            FreezePlayer(TargetPlayer, ?Attacker := MaybeAttacker)

    ApplyFreeze<private>(Victim : player, Target : fort_character, ExpectedGen : int, Duration : float)<suspends> : void =
        Target.PutInStasis(stasis_args{})
        if (DebugLog?):
            Print("[freeze_on_hit] Target frozen for {Duration}s")
        Sleep(Duration)

        # Only release if no newer freeze extended the timer and target is still active.
        if (CurrentGen := FreezeGeneration[Victim], CurrentGen = ExpectedGen):
            if (set FrozenState[Victim] = false) {}
            if (Victim.IsActive[], Target.IsActive[]):
                Target.ReleaseFromStasis()
