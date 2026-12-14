using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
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
# PET FOLLOW (CREATIVE PROP VERSION)
# ============================================================================
# Makes a placed Creative Prop smoothly follow behind/beside a player with a
# gentle hovering bob animation.
#
# UEFN Setup:
#   1. Place any Building Prop (Blueprint derived from BuildingProp) in your
#      level to act as the pet.
#      - Tip: Turn OFF collision on the prop ("Collision Preset: NoCollision")
#        so it never blocks or pushes the player.
#   2. Place a Button Device (or swap for a Player Spawner) to assign the pet.
#   3. Place this Verse device in your level and wire PetProp + EquipButton
#      in the Details panel.
#   4. If your pet mesh faces sideways, adjust PetYawOffsetDegrees (e.g. 90.0 or -90.0).
#
# Official Docs (Moving Props in Verse):
#   https://dev.epicgames.com/documentation/en-us/uefn/moving-props-in-verse
# ============================================================================

pet_follow_prop := class(creative_device):

    # The placed Creative Prop that will follow the player.
    @editable
    PetProp : creative_prop = creative_prop{}

    # Interacting with this button assigns the pet to that player.
    @editable
    EquipButton : button_device = button_device{}

    # How far behind/beside/above the player the pet hovers (in cm).
    # Negative Forward = behind the player. Positive Right = to the player's right.
    @editable
    FollowDistanceBehind : float = 110.0

    @editable
    FollowOffsetRight : float = 85.0

    @editable
    FollowHeightOffset : float = 40.0

    # Hovering bob animation settings.
    @editable
    BobHeight : float = 10.0

    @editable
    BobSpeed : float = 4.0

    # How smoothly the pet catches up (lower = snappier, higher = floatier).
    @editable
    MoveStepSeconds : float = 0.08

    # Extra yaw rotation if your prop's front doesn't match UE's +X forward axis.
    @editable
    PetYawOffsetDegrees : float = 0.0

    var CurrentOwner : ?agent = false
    var IsFollowing : logic = false

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Pet Follow (Prop) Script Started")
        EquipButton.InteractedWithEvent.Subscribe(OnEquipPet)

    OnEquipPet(Agent : agent) : void =
        set CurrentOwner = option{Agent}
        if (not IsFollowing?):
            set IsFollowing = true
            spawn { FollowLoop() }

    FollowLoop()<suspends> : void =
        var ElapsedTime : float = 0.0

        loop:
            if (Owner := CurrentOwner?, Character := Owner.GetFortCharacter[], Character.IsActive[]):
                CharTransform := Character.GetTransform()
                CharPos := CharTransform.Translation
                CharRot := CharTransform.Rotation

                # Compute flat horizontal Forward and Right vectors from the player's facing direction.
                RawForward := CharRot.GetLocalForward()
                FlatForward := vector3{X := RawForward.X, Y := RawForward.Y, Z := 0.0}
                FlatRight := vector3{X := -RawForward.Y, Y := RawForward.X, Z := 0.0}

                # Gentle up-and-down hover wave.
                BobOffset := BobHeight * Sin(ElapsedTime * BobSpeed)

                # Target position beside and slightly behind the player (stays out of camera view).
                TargetPos := CharPos - (FlatForward * FollowDistanceBehind) + (FlatRight * FollowOffsetRight) + vector3{X := 0.0, Y := 0.0, Z := FollowHeightOffset + BobOffset}

                # Face the same direction as the player (+ optional mesh yaw offset).
                YawPitchRoll := CharRot.GetYawPitchRollDegrees()
                TargetYaw := (YawPitchRoll[0] or 0.0) + PetYawOffsetDegrees
                TargetRot := MakeRotationFromYawPitchRollDegrees(TargetYaw, 0.0, 0.0)

                # Smoothly glide the prop to the target spot.
                if (PetProp.IsValid[]):
                    PetProp.MoveTo(TargetPos, TargetRot, MoveStepSeconds)
                    set ElapsedTime += MoveStepSeconds
                else:
                    Sleep(0.25)
            else:
                # Owner is respawning or not set yet — wait briefly before checking again.
                Sleep(0.2)
