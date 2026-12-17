using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Fortnite.com/Game }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# LIFE STEAL ABILITY
# ============================================================================
# Grants health to players who have the Life Steal perk whenever they damage
# another player. Subscribes damage events once per player (no stacking heal
# bug) and scopes healing strictly to players with Life Steal active.
#
# UEFN Setup:
#   1. Place a Class and Team Selector Device for your Life Steal class.
#   2. Optional: place a Default Class Selector to revoke Life Steal when switched.
#   3. Place this device, assign `LifeStealClass`, and tune `HealFraction`
#      (e.g. 0.5 = heal 50% of damage dealt, 1.0 = heal 100%).
# ============================================================================

life_steal_device := class(creative_device):

    @editable
    LifeStealClass : class_and_team_selector_device = class_and_team_selector_device{}

    # Optional: if players switch back to this class, Life Steal is removed.
    @editable
    OptionalRevokeClass : ?class_and_team_selector_device = false

    # Fraction of damage returned as health (0.5 = 50%, 1.0 = 100%).
    @editable
    HealFraction : float = 0.5

    @editable
    IncludeShieldDamage : logic = true

    @editable
    DebugLog : logic = false

    var HasLifeSteal : [player]logic = map{}
    var SubscribedPlayers : [player]logic = map{}

    OnBegin<override>()<suspends> : void =
        for (Player : GetPlayspace().GetPlayers()):
            SubscribePlayerDamage(Player)

        GetPlayspace().PlayerAddedEvent().Subscribe(SubscribePlayerDamage)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        LifeStealClass.ClassSwitchedEvent.Subscribe(OnGrantedLifeSteal)

        if (Revoke := OptionalRevokeClass?):
            Revoke.ClassSwitchedEvent.Subscribe(OnRevokedLifeSteal)

    SubscribePlayerDamage(Player : player) : void =
        if (Already := SubscribedPlayers[Player], Already?):
            return
        if (Character := Player.GetFortCharacter[]):
            if (set SubscribedPlayers[Player] = true) {}
            Character.DamagedEvent().Subscribe(OnCharacterDamaged)
            if (IncludeShieldDamage?):
                Character.DamagedShieldEvent().Subscribe(OnCharacterDamaged)
        else:
            spawn { WaitAndSubscribePlayerDamage(Player) }

    WaitAndSubscribePlayerDamage(Player : player)<suspends> : void =
        for (Attempt := 0..25):
            Sleep(0.2)
            if (not Player.IsActive[]):
                return
            if (Already := SubscribedPlayers[Player], Already?):
                return
            if (Character := Player.GetFortCharacter[]):
                if (set SubscribedPlayers[Player] = true) {}
                Character.DamagedEvent().Subscribe(OnCharacterDamaged)
                if (IncludeShieldDamage?):
                    Character.DamagedShieldEvent().Subscribe(OnCharacterDamaged)
                return

    OnGrantedLifeSteal(Agent : agent) : void =
        if (Player := player[Agent]):
            if (set HasLifeSteal[Player] = true) {}

    OnRevokedLifeSteal(Agent : agent) : void =
        if (Player := player[Agent]):
            if (set HasLifeSteal[Player] = false) {}

    OnCharacterDamaged(Result : damage_result) : void =
        if:
            Result.Amount > 0.0
            Instigator := Result.Instigator?
            AttackerAgent := Instigator.GetInstigatorAgent[]
            AttackerPlayer := player[AttackerAgent]
            Active := HasLifeSteal[AttackerPlayer]
            Active?
            Target := fort_character[Result.Target]
            TargetAgent := Target.GetAgent[]
            TargetAgent <> AttackerAgent
            AttackerChar := AttackerAgent.GetFortCharacter[]
            AttackerChar.IsActive[]
        then:
            HealAmount := Result.Amount * Max(0.0, HealFraction)
            if (HealAmount > 0.0):
                AttackerChar.Heal(HealAmount)
                if (DebugLog?):
                    Print("[life_steal] Healed attacker for {HealAmount}")

    OnPlayerRemoved(LeavingPlayer : player) : void =
        var UpdatedHas : [player]logic = map{}
        for (Key -> Val : HasLifeSteal, Key <> LeavingPlayer):
            if (set UpdatedHas[Key] = Val) {}
        set HasLifeSteal = UpdatedHas

        var UpdatedSub : [player]logic = map{}
        for (Key -> Val : SubscribedPlayers, Key <> LeavingPlayer):
            if (set UpdatedSub[Key] = Val) {}
        set SubscribedPlayers = UpdatedSub
