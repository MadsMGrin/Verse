using { /Fortnite.com/Devices }
using { /Verse.org/Random }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# RANDOM TELEPORTER ZONE
# ============================================================================
# Teleports any player entering `EntryZone` to a randomly chosen Teleporter
# Device from `Destinations`, with optional per-player avoid-repeat memory.
#
# UEFN Setup:
#   1. Place a Mutator Zone Device at the entrance -> assign `EntryZone`.
#   2. Place 2+ Teleporter Devices -> add them to `Destinations`.
# ============================================================================

random_teleporter_device := class(creative_device):

    @editable
    EntryZone : mutator_zone_device = mutator_zone_device{}

    @editable
    Destinations : []teleporter_device = array{}

    @editable
    AvoidImmediateRepeat : logic = true

    var LastDestByPlayer : [player]int = map{}

    OnBegin<override>()<suspends> : void =
        EntryZone.AgentEntersEvent.Subscribe(OnAgentEntered)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)

    OnAgentEntered(Agent : agent) : void =
        if (Destinations.Length = 0):
            return
        var Index : int = GetRandomInt(0, Destinations.Length - 1)
        if (Player := player[Agent]):
            if (AvoidImmediateRepeat?, Destinations.Length > 1, LastIdx := LastDestByPlayer[Player], LastIdx = Index):
                set Index = Mod[Index + 1, Destinations.Length] or 0
            if (set LastDestByPlayer[Player] = Index) {}

        if (Target := Destinations[Index]):
            Target.Teleport(Agent)

    OnPlayerRemoved(LeavingPlayer : player) : void =
        var Updated : [player]int = map{}
        for (Key -> Val : LastDestByPlayer, Key <> LeavingPlayer):
            if (set Updated[Key] = Val) {}
        set LastDestByPlayer = Updated
