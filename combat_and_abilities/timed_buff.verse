using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# TIMED ABILITY / BUFF ACTIVATOR
# ============================================================================
# Activates a timed class swap and/or Damage Amplifier Powerup when a player
# presses any of `ActivationButtons`, shows an optional HUD message, and cleanly
# reverts the player to `OptionalDefaultClass` when `BuffTimer` expires.
#
# UEFN Setup:
#   1. Place one or more Conditional Buttons (or regular costs) in `ActivationButtons`.
#   2. Place a Timer Device (`BuffTimer`) set to "Applies To: Triggering Player".
#   3. Optional: assign `OptionalBuffClass`, `OptionalDefaultClass`,
#      `OptionalDamagePowerup`, and `OptionalBuffHud`.
# ============================================================================

timed_buff_device<public> := class(creative_device):

    @editable
    ActivationButtons : []conditional_button_device = array{}

    @editable
    BuffTimer : timer_device = timer_device{}

    @editable
    OptionalBuffClass : ?class_and_team_selector_device = false

    @editable
    OptionalDefaultClass : ?class_and_team_selector_device = false

    @editable
    OptionalDamagePowerup : ?damage_amplifier_powerup_device = false

    @editable
    OptionalBuffHud : ?hud_message_device = false

    @editable
    DebugLog : logic = false

    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        for (Button : ActivationButtons):
            set Subscriptions += array{Button.ActivatedEvent.Subscribe(OnBuffActivated)}
        set Subscriptions += array{BuffTimer.SuccessEvent.Subscribe(OnBuffExpired)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}

    # Programmatically triggers the timed buff for `Agent`.
    ActivateBuff<public>(Agent : agent) : void =
        if (BuffClass := OptionalBuffClass?):
            BuffClass.ChangeClass(Agent)
        if (Powerup := OptionalDamagePowerup?):
            Powerup.Pickup(Agent)
        if (Hud := OptionalBuffHud?):
            Hud.Show(Agent)
        BuffTimer.Start(Agent)
        if (DebugLog?):
            Print("[timed_buff] Buff activated")

    OnBuffActivated<private>(Agent : agent) : void =
        ActivateBuff(Agent)

    OnBuffExpired<private>(MaybeAgent : ?agent) : void =
        if (Agent := MaybeAgent?, DefaultClass := OptionalDefaultClass?):
            DefaultClass.ChangeClass(Agent)
            if (DebugLog?):
                Print("[timed_buff] Buff expired -> reverted to default class")
