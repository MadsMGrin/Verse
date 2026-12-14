using { /Fortnite.com/Devices }
using { /Fortnite.com/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Colors }
using { /Verse.org/Random }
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
# FLOATING POPUP TEXT ("+50 Coins", "CRIT!") — FLICKER-FREE VERSE UI
# ============================================================================
# Spawns floating feedback text above the center of the player's screen that
# drifts upward with a slight horizontal wobble and fades out smoothly.
#
# How the flicker-free movement works:
#   Verse UI canvas slots do not have a SetPosition() method. Instead of
#   removing & re-adding widgets every frame (which flickers), we place two
#   invisible spacer color_blocks (PadX and PadY) in nested stack_boxes and
#   resize them with SetDesiredSize() each animation step!
#
# UEFN Setup:
#   1. Drop this file into your project.
#   2. Call ShowFloater(Player, "+50 Coins", NamedColors.Gold) from any script!
#   3. Optional: Place `floater_example_device` in your level and wire
#      TestButton to preview floating popups in-game.
#
# Official Epic Documentation (In-Game UI in Verse):
#   https://dev.epicgames.com/documentation/en-us/uefn/creating-in-game-ui-in-verse
# ============================================================================

# Screen zone (1920x1080 UI units) — sits cleanly above the player's head.
FloaterMinX : float = 760.0
FloaterMaxX : float = 1100.0
FloaterMinY : float = 340.0
FloaterMaxY : float = 460.0
FloaterRisePixels : float = 85.0
FloaterSideDrift : float = 45.0
FloaterDurationSeconds : float = 1.0
FloaterAnimationSteps : int = 20

FloaterMessage<localizes>(Text : string) : message = "{Text}"

FloaterClampOpacity(Value : float)<transacts> : type{_X : float where 0.0 <= _X, _X <= 1.0} =
    Clamped := Clamp(Value, 0.0, 1.0)
    if (Valid := type{_X : float where 0.0 <= _X, _X <= 1.0}[Clamped]):
        return Valid
    return 0.0

# A movable UI wrapper using invisible X/Y spacer blocks for smooth animation.
movable_ui_sprite := class:
    Root : widget
    PadX : color_block
    PadY : color_block

    MoveTo(Position : vector2) : void =
        PadX.SetDesiredSize(vector2{X := Max(1.0, Position.X), Y := 1.0})
        PadY.SetDesiredSize(vector2{X := 1.0, Y := Max(1.0, Position.Y)})

MakeMovableSprite(Content : widget, StartPos : vector2) : movable_ui_sprite =
    PadX := color_block{DefaultColor := NamedColors.Black, DefaultOpacity := 0.0, DefaultDesiredSize := vector2{X := 1.0, Y := 1.0}}
    PadY := color_block{DefaultColor := NamedColors.Black, DefaultOpacity := 0.0, DefaultDesiredSize := vector2{X := 1.0, Y := 1.0}}

    Row := stack_box:
        Orientation := orientation.Horizontal
        Slots := array:
            stack_box_slot{Widget := PadX}
            stack_box_slot{Widget := Content, VerticalAlignment := vertical_alignment.Top}

    Root := stack_box:
        Orientation := orientation.Vertical
        Slots := array:
            stack_box_slot{Widget := PadY, HorizontalAlignment := horizontal_alignment.Left}
            stack_box_slot{Widget := Row, HorizontalAlignment := horizontal_alignment.Left}

    Sprite := movable_ui_sprite{Root := Root, PadX := PadX, PadY := PadY}
    Sprite.MoveTo(StartPos)
    return Sprite

# One canvas layer per player that hosts all active floating popups.
player_floater_layer := class:
    LayerCanvas : canvas

    PlayFloater(Text : string, TextColor : color)<suspends> : void =
        Label := text_block{
            DefaultText := FloaterMessage(Text)
            DefaultTextColor := TextColor
            DefaultShadowOffset := option{vector2{X := 2.0, Y := 2.0}}
            DefaultShadowColor := NamedColors.Black
        }

        StartX := GetRandomFloat(FloaterMinX, FloaterMaxX)
        StartY := GetRandomFloat(FloaterMinY, FloaterMaxY)
        DriftX := GetRandomFloat(-FloaterSideDrift, FloaterSideDrift)

        Sprite := MakeMovableSprite(Label, vector2{X := StartX, Y := StartY})
        LayerCanvas.AddWidget(canvas_slot{
            Anchors := anchors{Minimum := vector2{X := 0.0, Y := 0.0}, Maximum := vector2{X := 0.0, Y := 0.0}}
            Alignment := vector2{X := 0.0, Y := 0.0}
            Offsets := margin{Left := 0.0, Top := 0.0, Right := 0.0, Bottom := 0.0}
            SizeToContent := true
            Widget := Sprite.Root
        })

        for (Step := 1..FloaterAnimationSteps):
            T := (Step * 1.0) / (FloaterAnimationSteps * 1.0)
            # Ease-out curve: rises fast at first, then slows down gracefully.
            EaseOut := 1.0 - (1.0 - T) * (1.0 - T)
            Sprite.MoveTo(vector2{
                X := StartX + DriftX * T
                Y := StartY - FloaterRisePixels * EaseOut
            })

            # Hold full opacity for the first 60%, then fade smoothly to 0.
            Fade :=
                if (T < 0.6):
                    1.0
                else:
                    1.0 - (T - 0.6) / 0.4
            Label.SetTextOpacity(FloaterClampOpacity(Fade))
            Label.SetShadowOpacity(FloaterClampOpacity(Fade * 0.7))

            Sleep(FloaterDurationSeconds / (FloaterAnimationSteps * 1.0))

        LayerCanvas.RemoveWidget(Sprite.Root)

var SessionFloaterLayers : weak_map(session, [player]player_floater_layer) = map{}

GetOrCreateFloaterLayer(Player : player) : ?player_floater_layer =
    if (Existing := SessionFloaterLayers[GetSession()][Player]):
        return option{Existing}
    else if (PlayerUI := GetPlayerUI[Player]):
        NewLayer := player_floater_layer{LayerCanvas := canvas{}}
        PlayerUI.AddWidget(NewLayer.LayerCanvas)
        ExistingMap := SessionFloaterLayers[GetSession()] or map{}
        if (set SessionFloaterLayers[GetSession()] = ConcatenateMaps(ExistingMap, map{Player => NewLayer})) {}
        return option{NewLayer}
    return false

# Call this from ANY Verse script to spawn a floating popup for a player!
ShowFloater<public>(Player : player, Text : string, TextColor : color) : void =
    MaybeLayer := GetOrCreateFloaterLayer(Player)
    if (Layer := MaybeLayer?):
        spawn { Layer.PlayFloater(Text, TextColor) }

# Optional test device — wire a Button Device to preview floating popups in-game.
floater_example_device := class(creative_device):

    @editable
    TestButton : button_device = button_device{}

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Floaters UI Script Started")
        TestButton.InteractedWithEvent.Subscribe(OnTestPressed)

    OnTestPressed(Agent : agent) : void =
        if (Player := player[Agent]):
            ShowFloater(Player, "+50 Coins", NamedColors.Gold)
