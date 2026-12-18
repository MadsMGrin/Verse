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

life_steal_device<public> := class(creative_device):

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

    var HasLifeSteal<private> : [player]logic = map{}
    var PlayerSubscriptions<private> : [player][]cancelable = map{}
    var DeviceSubscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        Playspace := GetPlayspace()
        for (Player : Playspace.GetPlayers()):
            SubscribePlayerDamage(Player)

        set DeviceSubscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(SubscribePlayerDamage),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved),
            LifeStealClass.ClassSwitchedEvent.Subscribe(OnGrantedLifeSteal)
        }

        if (Revoke := OptionalRevokeClass?):
            set DeviceSubscriptions += array{Revoke.ClassSwitchedEvent.Subscribe(OnRevokedLifeSteal)}

    OnEnd<override>() : void =
        for (Sub : DeviceSubscriptions):
            Sub.Cancel()
        set DeviceSubscriptions = array{}

        for (Player -> Subs : PlayerSubscriptions):
            for (Sub : Subs):
                Sub.Cancel()
        set PlayerSubscriptions = map{}
        set HasLifeSteal = map{}

    # Programmatically grants Life Steal to `Player`.
    GrantLifeSteal<public>(Player : player) : void =
        if (set HasLifeSteal[Player] = true) {}

    # Programmatically revokes Life Steal from `Player`.
    RevokeLifeSteal<public>(Player : player) : void =
        if (set HasLifeSteal[Player] = false) {}

    # Returns true if `Player` currently has Life Steal active.
    HasLifeStealActive<public>(Player : player)<transacts> : logic =
        HasLifeSteal[Player] or false

    SubscribePlayerDamage<private>(Player : player) : void =
        if (PlayerSubscriptions[Player]):
            return
        if (Character := Player.GetFortCharacter[]):
            var Subs : []cancelable = array{Character.DamagedEvent().Subscribe(OnCharacterDamaged)}
            if (IncludeShieldDamage?):
                set Subs += array{Character.DamagedShieldEvent().Subscribe(OnCharacterDamaged)}
            if (set PlayerSubscriptions[Player] = Subs) {}
        else:
            spawn { WaitAndSubscribePlayerDamage(Player) }

    WaitAndSubscribePlayerDamage<private>(Player : player)<suspends> : void =
        for (Attempt := 0..25):
            Sleep(0.2)
            if (not Player.IsActive[]):
                return
            if (PlayerSubscriptions[Player]):
                return
            if (Character := Player.GetFortCharacter[]):
                var Subs : []cancelable = array{Character.DamagedEvent().Subscribe(OnCharacterDamaged)}
                if (IncludeShieldDamage?):
                    set Subs += array{Character.DamagedShieldEvent().Subscribe(OnCharacterDamaged)}
                if (set PlayerSubscriptions[Player] = Subs) {}
                return

    OnGrantedLifeSteal<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            GrantLifeSteal(Player)

    OnRevokedLifeSteal<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            RevokeLifeSteal(Player)

    OnCharacterDamaged<private>(Result : damage_result) : void =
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

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        if (Subs := PlayerSubscriptions[LeavingPlayer]):
            for (Sub : Subs):
                Sub.Cancel()

        var UpdatedHas : [player]logic = map{}
        for (Key -> Val : HasLifeSteal, Key <> LeavingPlayer):
            if (set UpdatedHas[Key] = Val) {}
        set HasLifeSteal = UpdatedHas

        var UpdatedSub : [player][]cancelable = map{}
        for (Key -> Val : PlayerSubscriptions, Key <> LeavingPlayer):
            if (set UpdatedSub[Key] = Val) {}
        set PlayerSubscriptions = UpdatedSub
