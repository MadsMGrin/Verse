using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# FLOATING PET FOLLOWER (CREATIVE PROP)
# ============================================================================
# Smoothly hovers a Creative Prop beside and behind the player with sine-wave
# bobbing. Uses a yaw-only unit basis so looking up/down never pulls the pet
# into the player's camera, and cleanly releases ownership if the owner leaves.
#
# UEFN Setup:
#   1. Place your pet Creative Prop and a Button Device to equip/unequip it.
#   2. Place this device and assign `PetProp` and `EquipButton`.
#   3. Set `AllowStealing` to false if each pet prop should stay bound to its
#      current owner until they unequip or leave.
# ============================================================================

pet_follow_prop := class(creative_device):

    @editable
    PetProp : creative_prop = creative_prop{}

    @editable
    EquipButton : button_device = button_device{}

    @editable
    FollowDistanceBehind : float = 110.0

    @editable
    FollowOffsetRight : float = 85.0

    @editable
    FollowHeightOffset : float = 40.0

    @editable
    BobHeight : float = 10.0

    @editable
    BobSpeed : float = 4.0

    @editable
    MoveStepSeconds : float = 0.08

    @editable
    PetYawOffsetDegrees : float = 0.0

    @editable
    AllowStealing : logic = false

    var CurrentOwner : ?player = false
    var IsFollowing : logic = false

    OnBegin<override>()<suspends> : void =
        EquipButton.InteractedWithEvent.Subscribe(OnEquipPet)
        GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)

    OnEquipPet(Agent : agent) : void =
        if (Player := player[Agent]):
            if (Owner := CurrentOwner?):
                if (Owner = Player):
                    set CurrentOwner = false
                    return
                if (not AllowStealing?):
                    return
            set CurrentOwner = option{Player}
            if (not IsFollowing?):
                set IsFollowing = true
                spawn { FollowLoop() }

    OnPlayerRemoved(LeavingPlayer : player) : void =
        if (Owner := CurrentOwner?, Owner = LeavingPlayer):
            set CurrentOwner = false

    FollowLoop()<suspends> : void =
        var ElapsedTime : float = 0.0
        SafeStep := Max(0.03, MoveStepSeconds)

        loop:
            if (Owner := CurrentOwner?):
                if (Owner.IsActive[], Character := Owner.GetFortCharacter[], Character.IsActive[], PetProp.IsValid[]):
                    CharTransform := Character.GetTransform()
                    CharPos := CharTransform.Translation
                    YawDeg := CharTransform.Rotation.GetYawPitchRollDegrees()[0] or 0.0
                    YawOnlyRot := MakeRotationFromYawPitchRollDegrees(YawDeg, 0.0, 0.0)

                    FlatForward := YawOnlyRot.GetLocalForward()
                    FlatRight := YawOnlyRot.GetLocalRight()
                    BobOffset := BobHeight * Sin(ElapsedTime * BobSpeed)

                    TargetPos := CharPos - (FlatForward * FollowDistanceBehind) + (FlatRight * FollowOffsetRight) + vector3{X := 0.0, Y := 0.0, Z := FollowHeightOffset + BobOffset}
                    TargetRot := MakeRotationFromYawPitchRollDegrees(YawDeg + PetYawOffsetDegrees, 0.0, 0.0)

                    PetProp.MoveTo(TargetPos, TargetRot, SafeStep)
                    set ElapsedTime += SafeStep
                else:
                    Sleep(0.2)
            else:
                set IsFollowing = false
                break
