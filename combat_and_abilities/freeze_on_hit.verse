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
#      `FreezeTimer`, and `FreezeHud` if players activate the ability temporarily.
#   3. Place this device and wire the references below.
# ============================================================================

freeze_on_hit_device := class(creative_device):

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

    # Per-target generation counter prevents overlapping freeze timers from
    # releasing a player early when hit twice in a row.
    var FreezeGeneration : [fort_character]int = map{}
    var SubscribedPlayers : [player]logic = map{}

    OnBegin<override>()<suspends> : void =
        for (Player : GetPlayspace().GetPlayers()):
            SubscribePlayer(Player)
        GetPlayspace().PlayerAddedEvent().Subscribe(SubscribePlayer)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)

        for (Button : ActivationButtons):
            Button.ActivatedEvent.Subscribe(OnFreezeAbilityActivated)

        if (Timer := FreezeTimer?):
            Timer.SuccessEvent.Subscribe(OnFreezeAbilityExpired)

    SubscribePlayer(Player : player) : void =
        if (Subscribed := SubscribedPlayers[Player], Subscribed?):
            return
        if (Character := Player.GetFortCharacter[]):
            if (set SubscribedPlayers[Player] = true) {}
            Character.DamagedEvent().Subscribe(OnCharacterDamaged)
            Character.DamagedShieldEvent().Subscribe(OnCharacterDamaged)
        else:
            spawn { WaitAndSubscribePlayer(Player) }

    WaitAndSubscribePlayer(Player : player)<suspends> : void =
        for (Attempt := 0..25):
            Sleep(0.2)
            if (not Player.IsActive[]):
                return
            if (Subscribed := SubscribedPlayers[Player], Subscribed?):
                return
            if (Character := Player.GetFortCharacter[]):
                if (set SubscribedPlayers[Player] = true) {}
                Character.DamagedEvent().Subscribe(OnCharacterDamaged)
                Character.DamagedShieldEvent().Subscribe(OnCharacterDamaged)
                return

    OnPlayerRemoved(LeavingPlayer : player) : void =
        if (LeavingChar := LeavingPlayer.GetFortCharacter[]):
            var UpdatedFreeze : [fort_character]int = map{}
            for (Key -> Val : FreezeGeneration, Key <> LeavingChar):
                if (set UpdatedFreeze[Key] = Val) {}
            set FreezeGeneration = UpdatedFreeze

        var Updated : [player]logic = map{}
        for (Key -> Val : SubscribedPlayers, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set SubscribedPlayers = Updated

    OnFreezeAbilityActivated(Agent : agent) : void =
        if (Selector := FreezeClass?):
            Selector.ChangeClass(Agent)
        if (Hud := FreezeHud?):
            Hud.Show(Agent)
        if (Timer := FreezeTimer?):
            Timer.Start(Agent)

    OnFreezeAbilityExpired(MaybeAgent : ?agent) : void =
        if (Agent := MaybeAgent?, Selector := DefaultClass?):
            Selector.ChangeClass(Agent)

    OnCharacterDamaged(DamageResult : damage_result) : void =
        if:
            DamageResult.Amount > 0.0
            Instigator := DamageResult.Instigator?
            AttackerAgent := Instigator.GetInstigatorAgent[]
            FreezeItemDetector.IsHoldingItem[AttackerAgent]
            Target := fort_character[DamageResult.Target]
            Target.IsActive[]
            TargetAgent := Target.GetAgent[]
            TargetAgent <> AttackerAgent
        then:
            NextGen := (FreezeGeneration[Target] or 0) + 1
            if (set FreezeGeneration[Target] = NextGen) {}
            spawn { ApplyFreeze(Target, NextGen) }

    ApplyFreeze(Target : fort_character, ExpectedGen : int)<suspends> : void =
        Target.PutInStasis(stasis_args{})
        if (DebugLog?):
            Print("[freeze_on_hit] Target frozen for {FreezeDurationSeconds}s")
        Sleep(Max(0.1, FreezeDurationSeconds))

        # Only release if no newer freeze extended the timer and target is still active.
        if (CurrentGen := FreezeGeneration[Target], CurrentGen = ExpectedGen):
            if (Target.IsActive[]):
                Target.ReleaseFromStasis()
