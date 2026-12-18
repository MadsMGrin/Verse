using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# HELD-ITEM INVISIBILITY
# ============================================================================
# Turns a player invisible while they are actively holding the item configured
# on `ItemDetector`, and restores visibility the moment they switch away.
# Only calls Show()/Hide() on state transitions (never spams every tick).
#
# UEFN Setup:
#   1. Place a Conditional Button Device and set its Key Item to the trigger item
#      (e.g. a Keycard or Shadow Bomb). Hide it out of reach.
#   2. Place this device and assign `ItemDetector`.
# ============================================================================

item_invisibility_device<public> := class(creative_device):

    @editable
    ItemDetector : conditional_button_device = conditional_button_device{}

    @editable
    CheckIntervalSeconds : float = 0.25

    @editable
    DebugLog : logic = false

    var HiddenStateByPlayer<private> : [player]logic = map{}
    var Subscriptions<private> : []cancelable = array{}
    var CancelPollEvent<private> : event() = event(){}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }
        spawn { PollHeldItemLoop() }

    OnEnd<override>() : void =
        CancelPollEvent.Signal()
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        for (Player -> IsHidden : HiddenStateByPlayer, IsHidden?):
            if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[]):
                Character.Show()
        set HiddenStateByPlayer = map{}

    # Returns true if `Player` is currently hidden by this device.
    IsPlayerHidden<public>(Player : player)<transacts> : logic =
        HiddenStateByPlayer[Player] or false

    PollHeldItemLoop<private>()<suspends> : void =
        SafeInterval := Max(0.1, CheckIntervalSeconds)
        race:
            CancelPollEvent.Await()
            loop:
                Sleep(SafeInterval)
                for (Player : GetPlayspace().GetPlayers()):
                    if (Player.IsActive[], Character := Player.GetFortCharacter[], Character.IsActive[]):
                        ShouldHide : logic =
                            if (ItemDetector.IsHoldingItem[Player]):
                                true
                            else:
                                false
                        WasHidden : logic = HiddenStateByPlayer[Player] or false
                        if (ShouldHide <> WasHidden):
                            if (set HiddenStateByPlayer[Player] = ShouldHide) {}
                            if (ShouldHide?):
                                Character.Hide()
                                if (DebugLog?):
                                    Print("[item_invisibility] Player hidden")
                            else:
                                Character.Show()
                                if (DebugLog?):
                                    Print("[item_invisibility] Player visible")

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        var Updated : [player]logic = map{}
        for (Key -> Val : HiddenStateByPlayer, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set HiddenStateByPlayer = Updated
