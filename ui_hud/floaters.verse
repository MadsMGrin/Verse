using { /Fortnite.com/Devices }
using { /Fortnite.com/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Colors }
using { /Verse.org/Random }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# FLOATING REWARD / COMBAT TEXT (PURE VERSE UI)
# ============================================================================
# Spawns rising, ease-out, fading floating text labels centered relative to
# the player's HUD (resolution/aspect-ratio independent — zero UMG assets).
#
# UEFN Setup:
#   Call `ShowFloater(Player, "+50 Coins", NamedColors.Gold)` from any script,
#   or place `floater_example_device` with an optional Button Device to preview.
# ============================================================================

# Local box centered at screen (0.5, 0.5) so positions scale across all aspect ratios.
FloaterBoxHalfWidth : float = 360.0
FloaterBoxHalfHeight : float = 280.0
FloaterOffsetMinX : float = -170.0
FloaterOffsetMaxX : float = 170.0
FloaterOffsetMinY : float = -140.0
FloaterOffsetMaxY : float = -20.0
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

movable_ui_sprite<internal> := class:
    Root : widget
    PadX : color_block
    PadY : color_block

    MoveTo(Position : vector2) : void =
        PadX.SetDesiredSize(vector2{X := Max(1.0, Position.X), Y := 1.0})
        PadY.SetDesiredSize(vector2{X := 1.0, Y := Max(1.0, Position.Y)})

MakeMovableSprite<internal>(Content : widget, StartPos : vector2) : movable_ui_sprite =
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

player_floater_layer<internal> := class:
    Owner : player
    RootCanvas : canvas
    LayerCanvas : canvas

    PlayFloater(Text : string, TextColor : color)<suspends> : void =
        Label := text_block{
            DefaultText := FloaterMessage(Text)
            DefaultTextColor := TextColor
            DefaultShadowOffset := option{vector2{X := 2.0, Y := 2.0}}
            DefaultShadowColor := NamedColors.Black
        }

        StartX := FloaterBoxHalfWidth + GetRandomFloat(FloaterOffsetMinX, FloaterOffsetMaxX)
        StartY := FloaterBoxHalfHeight + GetRandomFloat(FloaterOffsetMinY, FloaterOffsetMaxY)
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
            if (not Owner.IsActive[]):
                LayerCanvas.RemoveWidget(Sprite.Root)
                return
            T := (Step * 1.0) / (FloaterAnimationSteps * 1.0)
            EaseOut := 1.0 - (1.0 - T) * (1.0 - T)
            Sprite.MoveTo(vector2{
                X := StartX + DriftX * T
                Y := StartY - FloaterRisePixels * EaseOut
            })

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

PruneInactiveFloaterLayers<internal>(Existing : [player]player_floater_layer) : [player]player_floater_layer =
    var Active : [player]player_floater_layer = map{}
    for (P -> Layer : Existing):
        if (P.IsActive[]):
            if (set Active[P] = Layer) {}
    return Active

GetOrCreateFloaterLayer<internal>(Player : player) : ?player_floater_layer =
    if (Existing := SessionFloaterLayers[GetSession()][Player]):
        return option{Existing}
    else if (Player.IsActive[], PlayerUI := GetPlayerUI[Player]):
        InnerCanvas := canvas{}
        OuterCanvas := canvas:
            Slots := array:
                canvas_slot:
                    Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.5}, Maximum := vector2{X := 0.5, Y := 0.5}}
                    Alignment := vector2{X := 0.0, Y := 0.0}
                    Offsets := margin{
                        Left := -FloaterBoxHalfWidth
                        Top := -FloaterBoxHalfHeight
                        Right := FloaterBoxHalfWidth * 2.0
                        Bottom := FloaterBoxHalfHeight * 2.0
                    }
                    SizeToContent := false
                    Widget := InnerCanvas
        PlayerUI.AddWidget(OuterCanvas)

        NewLayer := player_floater_layer{Owner := Player, RootCanvas := OuterCanvas, LayerCanvas := InnerCanvas}
        ExistingMap := PruneInactiveFloaterLayers(SessionFloaterLayers[GetSession()] or map{})
        if (set SessionFloaterLayers[GetSession()] = ConcatenateMaps(ExistingMap, map{Player => NewLayer})) {}
        return option{NewLayer}
    return false

# Removes a player's floater HUD layer (call from `PlayerRemovedEvent` if desired).
RemovePlayerFloaterLayer<public>(Player : player) : void =
    if (ExistingMap := SessionFloaterLayers[GetSession()]):
        if (Layer := ExistingMap[Player], PlayerUI := GetPlayerUI[Player]):
            PlayerUI.RemoveWidget(Layer.RootCanvas)
        var Remaining : [player]player_floater_layer = map{}
        for (P -> L : ExistingMap, P <> Player, P.IsActive[]):
            if (set Remaining[P] = L) {}
        if (set SessionFloaterLayers[GetSession()] = Remaining) {}

ShowFloater<public>(Player : player, Text : string, TextColor : color) : void =
    if (Player.IsActive[]):
        MaybeLayer := GetOrCreateFloaterLayer(Player)
        if (Layer := MaybeLayer?):
            spawn { Layer.PlayFloater(Text, TextColor) }

floater_example_device<public> := class(creative_device):

    @editable
    OptionalTestButton : ?button_device = false

    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{GetPlayspace().PlayerRemovedEvent().Subscribe(RemovePlayerFloaterLayer)}
        if (Btn := OptionalTestButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnTestPressed)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}

    OnTestPressed<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            ShowFloater(Player, "+50 Coins", NamedColors.Gold)
