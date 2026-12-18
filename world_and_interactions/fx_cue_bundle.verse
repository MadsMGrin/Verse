using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# FX CUE BUNDLE (Root Audiovisual Feedback Primitive)
# ============================================================================
# Combines any subset of optional feedback devices (VFX Spawner, Audio Player,
# Cinematic Sequence, HUD Message) into one reusable cue with Play(Agent),
# PlayForAll(), Stop(Agent), and StopForAll().
#
# Note: `vfx_spawner_device` in UEFN is world-global (not per-agent), so
# `Play(Agent)` / `Stop(Agent)` restarts or disables `VfxDevice` for all
# players while Audio, Sequence, and HUD Message remain scoped to `Agent`.
#
# UEFN Setup:
#   1. Place this device and assign any combination of VfxDevice, AudioDevice,
#      SequenceDevice, and HudMessageDevice (leave unused slots empty).
#   2. Optional: assign RemoteManager and/or TriggerDevice for zero-code wiring,
#      or call CueBundle.Play(Agent) / CueBundle.PlayForAll() from your own Verse.
# ============================================================================

fx_cue_bundle_device<public> := class(creative_device):

    @editable
    VfxDevice : ?vfx_spawner_device = false

    @editable
    AudioDevice : ?audio_player_device = false

    @editable
    SequenceDevice : ?cinematic_sequence_device = false

    @editable
    HudMessageDevice : ?hud_message_device = false

    @editable
    RemoteManager : ?signal_remote_manager_device = false

    @editable
    ListenSecondarySignal : logic = false

    @editable
    TriggerDevice : ?trigger_device = false

    @editable
    CooldownSeconds : float = 0.0

    @editable
    BroadcastToAll : logic = false

    @editable
    DebugLog : logic = false

    var ReadyAtByPlayer<private> : [player]float = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        if (Remote := RemoteManager?):
            set Subscriptions += array{Remote.PrimarySignalEvent.Subscribe(OnActivated)}
            if (ListenSecondarySignal?):
                set Subscriptions += array{Remote.SecondarySignalEvent.Subscribe(OnActivated)}
        if (Trig := TriggerDevice?):
            set Subscriptions += array{Trig.TriggeredEvent.Subscribe(OnMaybeActivated)}
        set Subscriptions += array{GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        set ReadyAtByPlayer = map{}

    OnMaybeActivated<private>(MaybeAgent : ?agent) : void =
        if (Agent := MaybeAgent?):
            OnActivated(Agent)
        else if (BroadcastToAll?):
            PlayForAll()

    OnActivated<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            Now := GetSimulationElapsedTime()
            ReadyAt := ReadyAtByPlayer[Player] or 0.0
            if (Now < ReadyAt):
                return
            if (CooldownSeconds > 0.0):
                if (set ReadyAtByPlayer[Player] = Now + CooldownSeconds) {}
        if (BroadcastToAll?):
            PlayForAll()
        else:
            Play(Agent)

    # Plays all assigned cue devices for a single agent (note: VfxDevice is global in UEFN).
    Play<public>(Agent : agent) : void =
        if (Vfx := VfxDevice?):
            Vfx.Enable()
            Vfx.Restart()
        if (Audio := AudioDevice?):
            Audio.Play(Agent)
        if (Seq := SequenceDevice?):
            Seq.Play(Agent)
        if (Hud := HudMessageDevice?):
            Hud.Show(Agent)
        if (DebugLog?):
            Print("[fx_cue_bundle] Play(Agent)")

    # Plays all assigned cue devices globally for all players.
    PlayForAll<public>() : void =
        if (Vfx := VfxDevice?):
            Vfx.Enable()
            Vfx.Restart()
        if (Audio := AudioDevice?):
            Audio.Play()
        if (Seq := SequenceDevice?):
            Seq.Play()
        if (Hud := HudMessageDevice?):
            Hud.Show()
        if (DebugLog?):
            Print("[fx_cue_bundle] PlayForAll()")

    # Stops all assigned cue devices for a single agent (note: VfxDevice is global in UEFN).
    Stop<public>(Agent : agent) : void =
        if (Vfx := VfxDevice?):
            Vfx.Disable()
        if (Audio := AudioDevice?):
            Audio.Stop(Agent)
        if (Seq := SequenceDevice?):
            Seq.Stop(Agent)
        if (Hud := HudMessageDevice?):
            Hud.Hide(Agent)

    # Stops all assigned cue devices globally.
    StopForAll<public>() : void =
        if (Vfx := VfxDevice?):
            Vfx.Disable()
        if (Audio := AudioDevice?):
            Audio.Stop()
        if (Seq := SequenceDevice?):
            Seq.Stop()
        if (Hud := HudMessageDevice?):
            Hud.Hide()

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        var Updated : [player]float = map{}
        for (Key -> Val : ReadyAtByPlayer, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set ReadyAtByPlayer = Updated
