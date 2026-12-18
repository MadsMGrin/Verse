using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Fortnite.com/Game }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# SPAWN IMMUNITY (POST-SPAWN INVULNERABILITY WITH EARLY OFFENSE CANCEL)
# ============================================================================
# Grants players a configurable invulnerability window upon spawning (plus
# optional spawn shield, VFX Powerup, HUD banner, audio, and hook triggers).
# Automatically cancels early if the player deals damage to another player or
# presses a fire Input Trigger, and cleanly cancels timers on elimination or
# disconnect with zero leaked tasks.
#
# Multiplayer-safe: all state, timer cancellation events, and character
# subscriptions are tracked per `player` with join-in-progress support and
# full disconnect cleanup.
#
# UEFN Setup:
#   1. Place this device and assign your Player Spawner(s) to `PlayerSpawners`
#      (and/or enable `GrantOnJoin` / wire `OptionalGrantTrigger`).
#   2. Optional: assign `OptionalFireInputTrigger` (an Input Trigger Device
#      bound to Fire / Primary Action) to cancel immunity the instant a player
#      fires, even before a shot lands.
#   3. Optional: assign `OptionalVfxPowerup` (Visual Effect Powerup Device),
#      `OptionalHudMessage`, `OptionalStartAudio` / `OptionalEndAudio`, or
#      `OptionalImmunityStartedTrigger` / `OptionalImmunityEndedTrigger`.
# ============================================================================

spawn_immunity_end_reason<public> := enum:
    Expired
    DealtDamage
    FiredWeapon
    Eliminated
    LeftMatch
    Manual

spawn_immunity_state<internal> := class:
    var Active : logic = false
    var ExpiresAt : float = 0.0
    var Generation : int = 0
    var ActiveCancel : ?event() = false
    var Subscriptions : []cancelable = array{}

spawn_immunity_device<public> := class(creative_device):

    # Player Spawners that grant spawn immunity whenever a player spawns from them.
    @editable
    PlayerSpawners : []player_spawner_device = array{}

    # Also grant immunity when players are already present at round start or join in progress.
    @editable
    GrantOnJoin : logic = true

    # Duration of spawn invulnerability in seconds.
    @editable
    ImmunityDurationSeconds : float = 4.0

    # Cancel immunity immediately if the protected player deals damage to another player.
    @editable
    CancelOnDamageDealt : logic = true

    # Include shield damage when detecting early offense.
    @editable
    IncludeShieldDamage : logic = true

    # Optional Input Trigger bound to Fire/Attack to cancel immunity the moment the player shoots.
    @editable
    OptionalFireInputTrigger : ?input_trigger_device = false

    # Cancel immunity immediately when `OptionalFireInputTrigger` is pressed.
    @editable
    CancelOnFireInput : logic = true

    # Automatically register current & joining players with `OptionalFireInputTrigger`.
    @editable
    AutoRegisterFireInput : logic = true

    # Optional shield value applied on grant (-1.0 leaves current shield unchanged).
    @editable
    SpawnShieldAmount : float = -1.0

    # Optional Visual Effect Powerup applied during immunity and cleared on end.
    @editable
    OptionalVfxPowerup : ?visual_effect_powerup_device = false

    # Optional HUD Message shown while immune and hidden when immunity ends.
    @editable
    OptionalHudMessage : ?hud_message_device = false

    # Optional Audio Player played for the player when immunity starts.
    @editable
    OptionalStartAudio : ?audio_player_device = false

    # Optional Audio Player played for the player when immunity ends.
    @editable
    OptionalEndAudio : ?audio_player_device = false

    # Optional Trigger Device fired with the player when immunity starts.
    @editable
    OptionalImmunityStartedTrigger : ?trigger_device = false

    # Optional Trigger Device fired with the player when immunity ends.
    @editable
    OptionalImmunityEndedTrigger : ?trigger_device = false

    # Optional Trigger Device that grants spawn immunity to its triggering player on demand.
    @editable
    OptionalGrantTrigger : ?trigger_device = false

    @editable
    DebugLog : logic = false

    var StatesByPlayer<private> : [player]spawn_immunity_state = map{}
    var DeviceSubscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        for (Spawner : PlayerSpawners):
            set DeviceSubscriptions += array{Spawner.SpawnedEvent.Subscribe(OnPlayerSpawned)}

        if (FireInput := OptionalFireInputTrigger?):
            set DeviceSubscriptions += array{FireInput.PressedEvent.Subscribe(OnFireInputPressed)}

        if (GrantTrig := OptionalGrantTrigger?):
            set DeviceSubscriptions += array{GrantTrig.TriggeredEvent.Subscribe(OnGrantTriggered)}

        Playspace := GetPlayspace()
        set DeviceSubscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(OnPlayerAdded),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

        for (Player : Playspace.GetPlayers()):
            RegisterPlayer(Player)
            if (GrantOnJoin?):
                GrantImmunity(Player)

    OnEnd<override>() : void =
        for (Sub : DeviceSubscriptions):
            Sub.Cancel()
        set DeviceSubscriptions = array{}
        for (Player -> State : StatesByPlayer):
            EndImmunityInternal(Player, State, spawn_immunity_end_reason.Manual)
            for (Sub : State.Subscriptions):
                Sub.Cancel()
            set State.Subscriptions = array{}
            if (AutoRegisterFireInput?, FireInput := OptionalFireInputTrigger?):
                FireInput.Unregister(Player)
        set StatesByPlayer = map{}

    # Grants (or refreshes) spawn immunity for `Player`.
    GrantImmunity<public>(Player : player, ?CustomDuration : ?float = false) : void =
        if (not Player.IsActive[]):
            return
        Duration := CustomDuration? or ImmunityDurationSeconds
        if (Duration <= 0.0):
            return

        State := GetOrCreateState(Player)
        EnsureCharacterSubscriptions(Player, State)

        # Cancel any prior timer cleanly before starting the new window.
        CancelActiveTimer(State)

        set State.Generation += 1
        Token := State.Generation
        WasActive := State.Active
        set State.Active = true
        set State.ExpiresAt = GetSimulationElapsedTime() + Duration

        if (Character := Player.GetFortCharacter[], Character.IsActive[]):
            Character.SetVulnerability(false)
            if (SpawnShieldAmount >= 0.0):
                Character.SetShield(Clamp(SpawnShieldAmount, 0.0, Character.GetMaxShield()))

        if (Vfx := OptionalVfxPowerup?):
            Vfx.Pickup(Player)
        if (Hud := OptionalHudMessage?):
            Hud.Show(Player)
        if (not WasActive?):
            if (StartAudio := OptionalStartAudio?):
                StartAudio.Play(Player)
            if (StartTrig := OptionalImmunityStartedTrigger?):
                StartTrig.Trigger(Player)

        if (DebugLog?):
            Print("[spawn_immunity] Granted immunity for {Duration}s")

        WindowCancel := event(){}
        set State.ActiveCancel = option{WindowCancel}
        spawn { RunImmunityWindow(Player, State, WindowCancel, Duration, Token) }

    # Immediately ends spawn immunity for `Player` if currently active.
    RevokeImmunity<public>(Player : player, ?Reason : spawn_immunity_end_reason = spawn_immunity_end_reason.Manual) : void =
        if (State := StatesByPlayer[Player]):
            EndImmunityInternal(Player, State, Reason)

    # Succeeds if `Player` currently has active spawn immunity.
    IsImmune<public>(Player : player)<transacts><decides> : void =
        State := StatesByPlayer[Player]
        State.Active?

    # Returns remaining immunity seconds for `Player` (0.0 if not immune).
    GetRemainingSeconds<public>(Player : player)<transacts> : float =
        if (State := StatesByPlayer[Player], State.Active?):
            Remaining := State.ExpiresAt - GetSimulationElapsedTime()
            if (Remaining > 0.0):
                return Remaining
        return 0.0

    RunImmunityWindow(Player : player, State : spawn_immunity_state, WindowCancel : event(), Duration : float, Token : int)<suspends> : void =
        var TimedOut : logic = false
        race:
            block:
                Sleep(Duration)
                set TimedOut = true
            WindowCancel.Await()

        if (TimedOut?, State.Generation = Token, State.Active?):
            EndImmunityInternal(Player, State, spawn_immunity_end_reason.Expired)

    EndImmunityInternal(Player : player, State : spawn_immunity_state, Reason : spawn_immunity_end_reason) : void =
        WasActive := State.Active
        set State.Active = false
        set State.ExpiresAt = 0.0
        set State.Generation += 1
        CancelActiveTimer(State)

        if (not WasActive?):
            return

        if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[]):
            Character.SetVulnerability(true)

        if (Reason <> spawn_immunity_end_reason.LeftMatch):
            if (Vfx := OptionalVfxPowerup?):
                Vfx.Clear(Player)
            if (Hud := OptionalHudMessage?):
                Hud.Hide(Player)
            if (StartAudio := OptionalStartAudio?):
                StartAudio.Stop(Player)
            if (EndAudio := OptionalEndAudio?):
                EndAudio.Play(Player)
            if (EndTrig := OptionalImmunityEndedTrigger?):
                EndTrig.Trigger(Player)

        if (DebugLog?):
            Print("[spawn_immunity] Ended immunity ({ReasonToText(Reason)})")

    CancelActiveTimer(State : spawn_immunity_state) : void =
        if (CancelEvt := State.ActiveCancel?):
            set State.ActiveCancel = false
            CancelEvt.Signal()

    OnPlayerAdded(Player : player) : void =
        RegisterPlayer(Player)
        if (GrantOnJoin?):
            GrantImmunity(Player)

    OnPlayerSpawned(Agent : agent) : void =
        if (Player := player[Agent]):
            RegisterPlayer(Player)
            GrantImmunity(Player)

    OnGrantTriggered(MaybeAgent : ?agent) : void =
        if (Agent := MaybeAgent?, Player := player[Agent]):
            RegisterPlayer(Player)
            GrantImmunity(Player)

    OnFireInputPressed(Agent : agent) : void =
        if (not CancelOnFireInput?):
            return
        if (Player := player[Agent], State := StatesByPlayer[Player], State.Active?):
            EndImmunityInternal(Player, State, spawn_immunity_end_reason.FiredWeapon)

    OnCharacterDamaged(Result : damage_result) : void =
        if (not CancelOnDamageDealt?):
            return
        if:
            Result.Amount > 0.0
            Instigator := Result.Instigator?
            AttackerAgent := Instigator.GetInstigatorAgent[]
            AttackerPlayer := player[AttackerAgent]
            State := StatesByPlayer[AttackerPlayer]
            State.Active?
        then:
            # Ignore self-damage so fall/environmental ticks do not count as offensive fire.
            if (Target := fort_character[Result.Target], TargetAgent := Target.GetAgent[], TargetAgent = AttackerAgent):
                return
            EndImmunityInternal(AttackerPlayer, State, spawn_immunity_end_reason.DealtDamage)

    OnCharacterEliminated(Result : elimination_result) : void =
        if (VictimAgent := Result.EliminatedCharacter.GetAgent[], VictimPlayer := player[VictimAgent]):
            if (State := StatesByPlayer[VictimPlayer], State.Active?):
                EndImmunityInternal(VictimPlayer, State, spawn_immunity_end_reason.Eliminated)

    RegisterPlayer(Player : player) : void =
        State := GetOrCreateState(Player)
        EnsureCharacterSubscriptions(Player, State)
        if (AutoRegisterFireInput?, FireInput := OptionalFireInputTrigger?):
            FireInput.Register(Player)

    EnsureCharacterSubscriptions(Player : player, State : spawn_immunity_state) : void =
        if (State.Subscriptions.Length > 0):
            return
        if (Character := Player.GetFortCharacter[]):
            var Subs : []cancelable = array{
                Character.EliminatedEvent().Subscribe(OnCharacterEliminated),
                Character.DamagedEvent().Subscribe(OnCharacterDamaged)
            }
            if (IncludeShieldDamage?):
                set Subs += array{Character.DamagedShieldEvent().Subscribe(OnCharacterDamaged)}
            set State.Subscriptions = Subs

    GetOrCreateState(Player : player) : spawn_immunity_state =
        if (Existing := StatesByPlayer[Player]):
            return Existing
        Created := spawn_immunity_state{}
        if (set StatesByPlayer[Player] = Created) {}
        return Created

    OnPlayerRemoved(LeavingPlayer : player) : void =
        if (State := StatesByPlayer[LeavingPlayer]):
            EndImmunityInternal(LeavingPlayer, State, spawn_immunity_end_reason.LeftMatch)
            for (Sub : State.Subscriptions):
                Sub.Cancel()
            set State.Subscriptions = array{}

        if (AutoRegisterFireInput?, FireInput := OptionalFireInputTrigger?):
            FireInput.Unregister(LeavingPlayer)

        var Updated : [player]spawn_immunity_state = map{}
        for (Key -> Val : StatesByPlayer, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set StatesByPlayer = Updated

    ReasonToText(Reason : spawn_immunity_end_reason)<transacts> : string =
        case (Reason):
            spawn_immunity_end_reason.Expired => "Expired"
            spawn_immunity_end_reason.DealtDamage => "DealtDamage"
            spawn_immunity_end_reason.FiredWeapon => "FiredWeapon"
            spawn_immunity_end_reason.Eliminated => "Eliminated"
            spawn_immunity_end_reason.LeftMatch => "LeftMatch"
            spawn_immunity_end_reason.Manual => "Manual"
