using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# CLOSEST PLAYER TARGETING HELPERS
# ============================================================================
# Reusable `<decides>` spatial helpers for finding the nearest active player
# to any world position (optionally excluding the source character and capping
# search range). Fails cleanly when no valid target exists instead of returning
# the caller themselves.
#
# UEFN Setup:
#   No devices required. Call `FindClosestCharacter[Players, Origin, ?Exclude, ?MaxRangeCm]`
#   from any ability, turret, or targeting script.
# ============================================================================

FindClosestCharacter<public>(
    AllPlayers : []player,
    Origin : vector3,
    ?Exclude : ?fort_character = false,
    ?MaxRangeCm : float = 0.0
)<decides><transacts> : fort_character =
    var BestChar : ?fort_character = false
    var BestDist : float =
        if (MaxRangeCm > 0.0):
            MaxRangeCm
        else:
            1000000000.0

    for (Player : AllPlayers):
        if (Player.IsActive[], Candidate := Player.GetFortCharacter[], Candidate.IsActive[]):
            IsExcluded : logic =
                if (Skip := Exclude?, Candidate = Skip):
                    true
                else:
                    false
            if (not IsExcluded?):
                Dist := Distance(Origin, Candidate.GetTransform().Translation)
                if (Dist < BestDist):
                    set BestDist = Dist
                    set BestChar = option{Candidate}

    BestChar?

player_targeting_example_device<public> := class(creative_device):

    @editable
    OptionalTestButton : ?button_device = false

    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        if (Btn := OptionalTestButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnTestPressed)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}

    OnTestPressed<private>(Agent : agent) : void =
        if (SelfChar := Agent.GetFortCharacter[]):
            Origin := SelfChar.GetTransform().Translation
            if (Nearest := FindClosestCharacter[GetPlayspace().GetPlayers(), Origin, ?Exclude := option{SelfChar}]):
                Dist := Distance(Origin, Nearest.GetTransform().Translation)
                Print("[player_targeting] Closest other player is {Dist} cm away")
            else:
                Print("[player_targeting] No other active players found")
