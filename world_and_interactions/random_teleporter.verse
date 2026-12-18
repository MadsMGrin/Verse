using { /Fortnite.com/Devices }
using { /Verse.org/Random }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# RANDOM TELEPORTER ZONE
# ============================================================================
# Teleports any player entering `EntryZone` to a randomly chosen Teleporter
# Device from `Destinations`, with uniform per-player avoid-repeat memory.
#
# UEFN Setup:
#   1. Place a Mutator Zone Device at the entrance -> assign `EntryZone`.
#   2. Place 2+ Teleporter Devices -> add them to `Destinations`.
# ============================================================================

random_teleporter_device<public> := class(creative_device):

    @editable
    EntryZone : mutator_zone_device = mutator_zone_device{}

    @editable
    Destinations : []teleporter_device = array{}

    @editable
    AvoidImmediateRepeat : logic = true

    @editable
    DebugLog : logic = false

    var LastDestByPlayer<private> : [player]int = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{
            EntryZone.AgentEntersEvent.Subscribe(OnAgentEntered),
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        set LastDestByPlayer = map{}

    # Programmatically teleports `Agent` to a random destination (returns chosen index or -1).
    TeleportAgent<public>(Agent : agent) : int =
        if (Destinations.Length = 0):
            return -1

        var Index : int = 0
        if (Destinations.Length > 1):
            if (AvoidImmediateRepeat?, Player := player[Agent], LastIdx := LastDestByPlayer[Player], LastIdx >= 0, LastIdx < Destinations.Length):
                Raw := GetRandomInt(0, Destinations.Length - 2)
                set Index = if (Raw >= LastIdx) then Raw + 1 else Raw
            else:
                set Index = GetRandomInt(0, Destinations.Length - 1)

        if (Player := player[Agent]):
            if (set LastDestByPlayer[Player] = Index) {}

        if (Target := Destinations[Index]):
            Target.Teleport(Agent)
            if (DebugLog?):
                Print("[random_teleporter] Teleported agent to destination #{Index}")
            return Index
        return -1

    OnAgentEntered<private>(Agent : agent) : void =
        TeleportAgent(Agent)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        var Updated : [player]int = map{}
        for (Key -> Val : LastDestByPlayer, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set LastDestByPlayer = Updated
