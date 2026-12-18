using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# INPUT IMPULSE ABILITY (DIRECTIONAL DASH / AIR-BOOST)
# ============================================================================
# Input Trigger-driven directional dash and/or mid-air boost powered by a
# Movement Modulator Device and/or a Launch Trigger Device, paired with
# independent per-player cooldowns, charge pools, and ground/air charge resets.
#
# Multiplayer-safe: all cooldown, charge, air-use, and landing-watcher state is
# tracked per `player` with zero cross-player interference and clean disconnect
# cleanup.
#
# UEFN Setup:
#   1. Place an Input Trigger Device (bind your desired action, e.g. Crouch,
#      Sprint, or Fire) and assign it to `InputTrigger`.
#   2. Place a Movement Modulator Device configured with Forward Impulse (and/or
#      a Trigger Device wired to a Launch Pad / VFX / Audio) and assign it to
#      `OptionalMovementModulator` and/or `OptionalLaunchTrigger`.
#   3. Optional: assign `OptionalAirMovementModulator` / `OptionalAirLaunchTrigger`
#      for a distinct mid-air boost feel, then tune charges and cooldowns below.
# ============================================================================

impulse_player_state<internal> := class:
    var Charges : int = 1
    var NextReadyAt : float = 0.0
    var NextRechargeAt : float = 0.0
    var AirChargesUsed : int = 0
    var WatchingLanding : logic = false
    var Generation : int = 0

input_impulse_ability_device<public> := class(creative_device):

    @editable
    InputTrigger : input_trigger_device = input_trigger_device{}

    # Automatically registers all current & joining players with `InputTrigger`.
    @editable
    AutoRegisterPlayers : logic = true

    # Primary Movement Modulator activated on dash (set Forward Impulse in Details).
    @editable
    OptionalMovementModulator : ?movement_modulator_device = false

    # Optional separate Movement Modulator used when activating in mid-air.
    # Falls back to `OptionalMovementModulator` if unset.
    @editable
    OptionalAirMovementModulator : ?movement_modulator_device = false

    # Optional Trigger Device fired with the activating agent on ground or air impulse.
    @editable
    OptionalLaunchTrigger : ?trigger_device = false

    # Optional separate Trigger Device fired when activating in mid-air.
    # Falls back to `OptionalLaunchTrigger` if unset.
    @editable
    OptionalAirLaunchTrigger : ?trigger_device = false

    # Optional Trigger Device fired when a player's charges reset upon landing.
    @editable
    OptionalGroundResetTrigger : ?trigger_device = false

    # Optional Trigger Device fired when input is pressed on cooldown or with 0 charges.
    @editable
    OptionalCooldownRejectedTrigger : ?trigger_device = false

    # Maximum stored impulse charges per player (clamped >= 1).
    @editable
    MaxCharges : int = 2

    # Maximum mid-air impulses allowed before touching the ground (0 = unlimited up to MaxCharges).
    @editable
    MaxAirCharges : int = 1

    # Minimum per-player cooldown between consecutive impulses (seconds).
    @editable
    CooldownSeconds : float = 0.75

    # Time to passively regenerate 1 charge (seconds). Set <= 0.0 to disable timed recharge.
    @editable
    ChargeRechargeSeconds : float = 3.0

    @editable
    AllowOnGround : logic = true

    @editable
    AllowInAir : logic = true

    @editable
    AllowWhileDownButNotOut : logic = false

    # Resets the player's air-boost counter when they land on the ground.
    @editable
    ResetAirChargesOnGround : logic = true

    # If true, landing from mid-air immediately refills all charges to `MaxCharges`.
    @editable
    RefillAllChargesOnGround : logic = false

    # Resets charges and cooldown if the player is eliminated while airborne.
    @editable
    ResetOnElimination : logic = true

    # Poll interval for the per-player landing watcher (only active while airborne).
    @editable
    GroundCheckIntervalSeconds : float = 0.1

    @editable
    DebugLog : logic = false

    ActivatedEvent<public> : event(agent) = event(agent){}
    AirActivatedEvent<public> : event(agent) = event(agent){}
    GroundResetEvent<public> : event(player) = event(player){}

    var StateByPlayer<private> : [player]impulse_player_state = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        Playspace := GetPlayspace()
        for (Player : Playspace.GetPlayers()):
            InitPlayer(Player)
        set Subscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(InitPlayer),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved),
            InputTrigger.PressedEvent.Subscribe(OnInputPressed)
        }

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        for (Player -> State : StateByPlayer):
            set State.Generation += 1
            set State.WatchingLanding = false
            if (AutoRegisterPlayers?):
                InputTrigger.Unregister(Player)
        set StateByPlayer = map{}

    InitPlayer(Player : player) : void =
        if (not StateByPlayer[Player]):
            NewState := impulse_player_state{Charges := GetSafeMaxCharges()}
            if (set StateByPlayer[Player] = NewState) {}
        if (AutoRegisterPlayers?):
            InputTrigger.Register(Player)

    OnPlayerRemoved(LeavingPlayer : player) : void =
        if (Existing := StateByPlayer[LeavingPlayer]):
            set Existing.Generation += 1
            set Existing.WatchingLanding = false
        if (AutoRegisterPlayers?):
            InputTrigger.Unregister(LeavingPlayer)
        var Updated : [player]impulse_player_state = map{}
        for (Key -> Val : StateByPlayer, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set StateByPlayer = Updated

    OnInputPressed(Agent : agent) : void =
        TryActivateImpulse(Agent)

    # Attempts to fire the impulse ability for `Agent`. Returns true if activated.
    TryActivateImpulse<public>(Agent : agent) : logic =
        if (Player := player[Agent]):
            if (Character := Player.GetFortCharacter[], Character.IsActive[]):
                if (not AllowWhileDownButNotOut?, Character.IsDownButNotOut[]):
                    return false

                State := GetOrCreateState(Player)
                Now := GetSimulationElapsedTime()
                SyncTimedCharges(State, Now)

                var IsAirborne : logic = true
                if (Character.IsOnGround[]):
                    set IsAirborne = false

                if (IsAirborne?):
                    if (not AllowInAir?):
                        return false
                else:
                    if (not AllowOnGround?):
                        return false

                if (Now < State.NextReadyAt):
                    FireRejectedCue(Agent)
                    if (DebugLog?):
                        Print("[input_impulse_ability] Rejected: on cooldown")
                    return false

                if (State.Charges <= 0):
                    FireRejectedCue(Agent)
                    if (DebugLog?):
                        Print("[input_impulse_ability] Rejected: out of charges")
                    return false

                if (IsAirborne?, MaxAirCharges > 0, State.AirChargesUsed >= MaxAirCharges):
                    FireRejectedCue(Agent)
                    if (DebugLog?):
                        Print("[input_impulse_ability] Rejected: air charges spent")
                    return false

                SafeMax := GetSafeMaxCharges()
                var WasFull : logic = false
                if (State.Charges >= SafeMax):
                    set WasFull = true

                set State.Charges = Max(0, State.Charges - 1)
                set State.NextReadyAt = Now + Max(0.0, CooldownSeconds)
                if (ChargeRechargeSeconds > 0.0):
                    if (WasFull? or State.NextRechargeAt <= 0.0):
                        set State.NextRechargeAt = Now + ChargeRechargeSeconds

                if (IsAirborne?):
                    set State.AirChargesUsed += 1

                ApplyImpulse(Agent, IsAirborne)

                if ((IsAirborne? and ResetAirChargesOnGround?) or RefillAllChargesOnGround?):
                    EnsureGroundWatcher(Player, State, IsAirborne)

                ActivatedEvent.Signal(Agent)
                if (IsAirborne?):
                    AirActivatedEvent.Signal(Agent)

                if (DebugLog?):
                    if (IsAirborne?):
                        Print("[input_impulse_ability] Air impulse fired ({State.Charges}/{SafeMax} charges left)")
                    else:
                        Print("[input_impulse_ability] Ground impulse fired ({State.Charges}/{SafeMax} charges left)")
                return true
        return false

    # Returns the player's current available charges (including any pending timed recharges).
    GetRemainingCharges<public>(Player : player)<transacts> : int =
        SafeMax := GetSafeMaxCharges()
        if (State := StateByPlayer[Player]):
            return ComputeEffectiveCharges(State, GetSimulationElapsedTime(), SafeMax)
        return SafeMax

    # Returns remaining per-use cooldown in seconds (0.0 if ready).
    GetCooldownRemaining<public>(Player : player)<transacts> : float =
        if (State := StateByPlayer[Player]):
            Remaining := State.NextReadyAt - GetSimulationElapsedTime()
            if (Remaining > 0.0):
                return Remaining
        return 0.0

    # Immediately restores full charges, air charges, and clears cooldown for `Player`.
    ResetPlayerCharges<public>(Player : player) : void =
        State := GetOrCreateState(Player)
        set State.Charges = GetSafeMaxCharges()
        set State.AirChargesUsed = 0
        set State.NextReadyAt = 0.0
        set State.NextRechargeAt = 0.0

    # Grants `Amount` charges to `Player` (clamped to `MaxCharges`).
    GrantCharge<public>(Player : player, Amount : int) : void =
        if (Amount <= 0):
            return
        State := GetOrCreateState(Player)
        SafeMax := GetSafeMaxCharges()
        SyncTimedCharges(State, GetSimulationElapsedTime())
        NewCharges := Min(SafeMax, State.Charges + Amount)
        set State.Charges = NewCharges
        if (NewCharges >= SafeMax):
            set State.NextRechargeAt = 0.0

    GetSafeMaxCharges()<transacts> : int =
        Max(1, MaxCharges)

    GetOrCreateState(Player : player) : impulse_player_state =
        if (Existing := StateByPlayer[Player]):
            return Existing
        NewState := impulse_player_state{Charges := GetSafeMaxCharges()}
        if (set StateByPlayer[Player] = NewState) {}
        return NewState

    ComputeEffectiveCharges(State : impulse_player_state, Now : float, SafeMax : int)<transacts> : int =
        if (ChargeRechargeSeconds > 0.0, State.Charges < SafeMax, State.NextRechargeAt > 0.0, Now >= State.NextRechargeAt):
            Elapsed := Now - State.NextRechargeAt
            if (ExtraGained := Floor[Elapsed / ChargeRechargeSeconds]):
                return Min(SafeMax, State.Charges + 1 + ExtraGained)
        return Min(SafeMax, Max(0, State.Charges))

    SyncTimedCharges(State : impulse_player_state, Now : float) : void =
        SafeMax := GetSafeMaxCharges()
        if (ChargeRechargeSeconds > 0.0, State.Charges < SafeMax, State.NextRechargeAt > 0.0, Now >= State.NextRechargeAt):
            Elapsed := Now - State.NextRechargeAt
            if (ExtraGained := Floor[Elapsed / ChargeRechargeSeconds]):
                Gained := 1 + ExtraGained
                NewCharges := Min(SafeMax, State.Charges + Gained)
                set State.Charges = NewCharges
                if (NewCharges >= SafeMax):
                    set State.NextRechargeAt = 0.0
                else:
                    set State.NextRechargeAt = State.NextRechargeAt + (ChargeRechargeSeconds * (Gained * 1.0))

    ApplyImpulse(Agent : agent, IsAirborne : logic) : void =
        if (IsAirborne?):
            if (AirMod := OptionalAirMovementModulator?):
                AirMod.Activate(Agent)
            else if (BaseMod := OptionalMovementModulator?):
                BaseMod.Activate(Agent)

            if (AirTrig := OptionalAirLaunchTrigger?):
                AirTrig.Trigger(Agent)
            else if (BaseTrig := OptionalLaunchTrigger?):
                BaseTrig.Trigger(Agent)
        else:
            if (BaseMod := OptionalMovementModulator?):
                BaseMod.Activate(Agent)
            if (BaseTrig := OptionalLaunchTrigger?):
                BaseTrig.Trigger(Agent)

    FireRejectedCue(Agent : agent) : void =
        if (RejectedTrig := OptionalCooldownRejectedTrigger?):
            RejectedTrig.Trigger(Agent)

    EnsureGroundWatcher(Player : player, State : impulse_player_state, StartedAirborne : logic) : void =
        if (State.WatchingLanding?):
            return
        set State.WatchingLanding = true
        ExpectedGen := State.Generation
        spawn { WatchForGroundReset(Player, State, ExpectedGen, StartedAirborne) }

    WatchForGroundReset(Player : player, State : impulse_player_state, ExpectedGen : int, StartedAirborne : logic)<suspends> : void =
        Interval := Max(0.05, GroundCheckIntervalSeconds)
        Sleep(Interval)

        var HasBeenAirborne : logic = StartedAirborne
        var GroundedWaitSeconds : float = 0.0
        MaxLiftoffGraceSeconds := 0.5

        loop:
            if (State.Generation <> ExpectedGen):
                break
            if (not Player.IsActive[]):
                break

            if (Character := Player.GetFortCharacter[]):
                if (not Character.IsActive[]):
                    if (ResetOnElimination?):
                        set State.Charges = GetSafeMaxCharges()
                        set State.AirChargesUsed = 0
                        set State.NextReadyAt = 0.0
                        set State.NextRechargeAt = 0.0
                    break

                if (Character.IsOnGround[]):
                    if (HasBeenAirborne?):
                        var DidReset : logic = false
                        if (ResetAirChargesOnGround?, State.AirChargesUsed > 0):
                            set State.AirChargesUsed = 0
                            set DidReset = true
                        if (RefillAllChargesOnGround?):
                            SafeMax := GetSafeMaxCharges()
                            if (State.Charges < SafeMax):
                                set State.Charges = SafeMax
                                set State.NextRechargeAt = 0.0
                                set DidReset = true
                        if (DidReset?):
                            if (ResetTrig := OptionalGroundResetTrigger?):
                                ResetTrig.Trigger(Player)
                            GroundResetEvent.Signal(Player)
                            if (DebugLog?):
                                Print("[input_impulse_ability] Ground reset applied")
                        break
                    else:
                        set GroundedWaitSeconds += Interval
                        if (GroundedWaitSeconds >= MaxLiftoffGraceSeconds):
                            break
                else:
                    set HasBeenAirborne = true

            Sleep(Interval)

        if (State.Generation = ExpectedGen):
            set State.WatchingLanding = false
