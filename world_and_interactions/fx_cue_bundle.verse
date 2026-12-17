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
# Replaces single-purpose wrappers (level-up FX, hit confirm, remote sound,
# remote cinematic, confetti celebration). Optionally wire a Signal Remote or
# Trigger Device directly with per-player anti-spam cooldown.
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

    var ReadyAtByPlayer : [player]float = map{}

    OnBegin<override>()<suspends> : void =
        if (Remote := RemoteManager?):
            Remote.PrimarySignalEvent.Subscribe(OnActivated)
            if (ListenSecondarySignal?):
                Remote.SecondarySignalEvent.Subscribe(OnActivated)
        if (Trig := TriggerDevice?):
            Trig.TriggeredEvent.Subscribe(OnMaybeActivated)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)

    OnMaybeActivated(MaybeAgent : ?agent) : void =
        if (Agent := MaybeAgent?):
            OnActivated(Agent)
        else if (BroadcastToAll?):
            PlayForAll()

    OnActivated(Agent : agent) : void =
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

    # Plays all assigned cue devices for a single agent.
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

    # Stops all assigned cue devices for a single agent.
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

    OnPlayerRemoved(LeavingPlayer : player) : void =
        var Updated : [player]float = map{}
        for (Key -> Val : ReadyAtByPlayer, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set ReadyAtByPlayer = Updated
