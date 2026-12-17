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

instant_respawn_device := class(creative_device):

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

    OnBegin<override>()<suspends> : void =
        ElimManager.EliminatedEvent.Subscribe(OnPlayerEliminated)

    OnPlayerEliminated(Agent : agent) : void =
        spawn { RespawnPlayer(Agent) }

    RespawnPlayer(Agent : agent)<suspends> : void =
        Sleep(Max(0.05, RespawnDelaySeconds))
        if (Player := player[Agent], Player.IsActive[]):
            if (Marker := OptionalRespawnMarker?, Marker.IsValid[]):
                T := Marker.GetTransform()
                Agent.Respawn(T.Translation, T.Rotation)
            else:
                Rot := MakeRotationFromYawPitchRollDegrees(RespawnYawDegrees, 0.0, 0.0)
                Agent.Respawn(RespawnPosition, Rot)
