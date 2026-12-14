using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

#    _______ .______    __  .__   __.  _______ .______   .__   __.     ______ .______    _______     ___   .___________. _______     _____.
#   /  _____||   _  \  |  | |  \ |  | |   ____||   _  \  |  \ |  |    /      ||   _  \  |   ____|   /   \  |           ||   ____|   /     |
#  |  |  __  |  |_)  | |  | |   \|  | |  |__   |  |_)  | |   \|  |   |  ,----'|  |_)  | |  |__     /  ^  \ `---|  |----`|  |__     |   (--`
#  |  | |_ | |      /  |  | |  . `  | |   __|  |      /  |  . `  |   |  |     |      /  |   __|   /  /_\  \    |  |     |   __|     \   \  
#  |  |__| | |  |\  \-.|  | |  |\   | |  |____ |  |\  \-.|  |\   |   |  `----.|  |\  \-.|  |____ /  _____  \   |  |     |  |____  .--)   | 
#   \______| | _| `.__||__| |__| \__| |_______|| _| `.__||__| \__|    \______|| _| `.__||_______/__/     \__\  |__|     |_______| |_____/  

#Discord: @Grinern
#Twitter: @GrinernCreates
#Youtube: @GrinernCreates

# ============================================================================
# PER-PLAYER COOLDOWN MANAGER
# ============================================================================
# A reusable, zero-timer-loop cooldown helper you can drop into any ability,
# shop button, or teleport script so you never have to write Sleep() cooldowns
# by hand again!
#
# How it works:
#   - Stores the exact simulation timestamp when each player's cooldown ends
#     (using GetSimulationElapsedTime()).
#   - Zero background loops running — checks are instant O(1) lookups!
#
# Methods on `cooldown_manager`:
#   - TryUse(Player)               -> Starts cooldown & succeeds if ready; fails if on cooldown.
#   - IsOnCooldown(Player)         -> Succeeds if the player is still waiting.
#   - GetRemainingSeconds(Player)  -> Exact seconds left (0.0 if ready).
#   - ResetCooldown(Player)        -> Immediately clears cooldown for one player.
#
# UEFN Setup:
#   1. Drop this file into your project and instantiate `cooldown_manager{}`
#      inside any script that needs ability cooldowns.
#   2. Optional: Place `cooldown_example_device` in your level and wire
#      `AbilityButton` to test the cooldown in-game.
# ============================================================================

cooldown_manager<public> := class:

    # Default cooldown length in seconds.
    DurationSeconds<public> : float = 5.0

    # Stores the simulation time (in seconds) when each player can use the action again.
    var ReadyAtByPlayer : [player]float = map{}

    # Returns how many seconds remain on the player's cooldown (0.0 if ready).
    GetRemainingSeconds<public>(Player : player)<transacts> : float =
        Now := GetSimulationElapsedTime()
        if (ReadyAt := ReadyAtByPlayer[Player]):
            Remaining := ReadyAt - Now
            if (Remaining > 0.0):
                return Remaining
        return 0.0

    # Succeeds if the player is currently on cooldown; fails if ready.
    IsOnCooldown<public>(Player : player)<decides><transacts> : void =
        GetRemainingSeconds(Player) > 0.0

    # Call this inside an `if` statement to guard an ability!
    # If ready: starts the cooldown and succeeds.
    # If still on cooldown: fails without modifying anything.
    TryUse<public>(Player : player)<decides><transacts> : void =
        Now := GetSimulationElapsedTime()
        ReadyAt := ReadyAtByPlayer[Player] or 0.0
        Now >= ReadyAt
        set ReadyAtByPlayer[Player] = Now + DurationSeconds

    # Clears a player's cooldown immediately (e.g. on round reset or powerup pickup).
    ResetCooldown<public>(Player : player) : void =
        if (set ReadyAtByPlayer[Player] = 0.0) {}

# Example Creative Device showing how to guard a Button Device with a cooldown.
cooldown_example_device := class(creative_device):

    @editable
    AbilityButton : button_device = button_device{}

    @editable
    AbilityCooldownSeconds : float = 5.0

    var DashCooldown : cooldown_manager = cooldown_manager{}

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Cooldown Manager Script Started")
        set DashCooldown = cooldown_manager{DurationSeconds := AbilityCooldownSeconds}
        AbilityButton.InteractedWithEvent.Subscribe(OnAbilityPressed)

    OnAbilityPressed(Agent : agent) : void =
        if (Player := player[Agent]):
            if (DashCooldown.TryUse[Player]):
                Print("Ability activated! Cooldown started for {AbilityCooldownSeconds}s.")
                # Put your ability logic here!
            else:
                SecondsLeft := Ceil[DashCooldown.GetRemainingSeconds(Player)] or 1
                Print("Ability on cooldown! Wait {SecondsLeft}s.")
