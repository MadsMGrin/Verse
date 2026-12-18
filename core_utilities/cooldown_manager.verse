using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PER-PLAYER COOLDOWN MANAGER
# ============================================================================
# Reusable, zero-device cooldown tracker for abilities, buttons, and actions.
# Call `TryUse[Player]` inside an `if` statement to guard any action, and call
# `RemovePlayer(Player)` from `PlayerRemovedEvent` to avoid stale entries.
#
# UEFN Setup:
#   Instantiate `cooldown_manager{DurationSeconds := 5.0}` in your device,
#   or place `cooldown_example_device` with an optional Button Device to test.
# ============================================================================

cooldown_manager<public> := class:

    DurationSeconds<public> : float = 5.0
    var ReadyAtByPlayer : [player]float = map{}

    GetRemainingSeconds<public>(Player : player)<transacts> : float =
        Now := GetSimulationElapsedTime()
        if (ReadyAt := ReadyAtByPlayer[Player]):
            Remaining := ReadyAt - Now
            if (Remaining > 0.0):
                return Remaining
        return 0.0

    IsOnCooldown<public>(Player : player)<decides><transacts> : void =
        GetRemainingSeconds(Player) > 0.0

    TryUse<public>(Player : player)<decides><transacts> : void =
        Now := GetSimulationElapsedTime()
        ReadyAt := ReadyAtByPlayer[Player] or 0.0
        Now >= ReadyAt
        set ReadyAtByPlayer[Player] = Now + Max(0.0, DurationSeconds)

    ResetCooldown<public>(Player : player) : void =
        if (set ReadyAtByPlayer[Player] = 0.0) {}

    RemovePlayer<public>(LeavingPlayer : player) : void =
        var Updated : [player]float = map{}
        for (Key -> Val : ReadyAtByPlayer, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set ReadyAtByPlayer = Updated

cooldown_example_device<public> := class(creative_device):

    @editable
    OptionalAbilityButton : ?button_device = false

    @editable
    AbilityCooldownSeconds : float = 5.0

    var DashCooldown<private> : cooldown_manager = cooldown_manager{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set DashCooldown = cooldown_manager{DurationSeconds := AbilityCooldownSeconds}
        set Subscriptions += array{GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)}
        if (Btn := OptionalAbilityButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnAbilityPressed)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        DashCooldown.RemovePlayer(LeavingPlayer)

    OnAbilityPressed<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            if (DashCooldown.TryUse[Player]):
                Print("[cooldown_manager] Activated ({AbilityCooldownSeconds}s cooldown)")
            else:
                SecondsLeft := Ceil[DashCooldown.GetRemainingSeconds(Player)] or 1
                Print("[cooldown_manager] On cooldown ({SecondsLeft}s left)")
