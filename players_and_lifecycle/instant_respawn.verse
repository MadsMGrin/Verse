using { /Fortnite.com/Devices }
using { /Fortnite.com/FortPlayerUtilities }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# INSTANT RESPAWN ON ELIMINATION
# ============================================================================
# Immediately respawns eliminated players at an editable coordinate or at the
# transform of an optional reference prop/marker — no respawn screen delay.
#
# UEFN Setup:
#   1. Place an Elimination Manager Device and assign `ElimManager`.
#   2. Either assign `OptionalRespawnMarker` (any prop placed where you want
#      players to respawn) OR set `RespawnPosition` + `RespawnYawDegrees`.
# ============================================================================

instant_respawn_device<public> := class(creative_device):

    @editable
    ElimManager : elimination_manager_device = elimination_manager_device{}

    # Optional: if assigned, players respawn at this prop's exact location & rotation.
    @editable
    OptionalRespawnMarker : ?creative_prop = false

    # Fallback world coordinates used if OptionalRespawnMarker is not set.
    @editable
    RespawnPosition : vector3 = vector3{X := 0.0, Y := 0.0, Z := 200.0}

    @editable
    RespawnYawDegrees : float = 0.0

    @editable
    RespawnDelaySeconds : float = 0.1

    @editable
    DebugLog : logic = false

    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{ElimManager.EliminatedEvent.Subscribe(OnPlayerEliminated)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}

    # Immediately respawns `Agent` at the configured marker or coordinates.
    RespawnAgentNow<public>(Agent : agent) : void =
        if (Player := player[Agent], Player.IsActive[]):
            if (Marker := OptionalRespawnMarker?, Marker.IsValid[]):
                T := Marker.GetTransform()
                Agent.Respawn(T.Translation, T.Rotation)
            else:
                Rot := MakeRotationFromYawPitchRollDegrees(RespawnYawDegrees, 0.0, 0.0)
                Agent.Respawn(RespawnPosition, Rot)
            if (DebugLog?):
                Print("[instant_respawn] Respawned player")

    OnPlayerEliminated<private>(Agent : agent) : void =
        spawn { RespawnPlayer(Agent) }

    RespawnPlayer<private>(Agent : agent)<suspends> : void =
        Sleep(Max(0.05, RespawnDelaySeconds))
        RespawnAgentNow(Agent)
