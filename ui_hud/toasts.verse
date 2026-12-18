using { /Fortnite.com/Devices }
using { /Fortnite.com/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Colors }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# QUEUED TOAST NOTIFICATIONS (PURE VERSE UI)
# ============================================================================
# Displays sleek, queued notification banners at the top-center of a player's
# screen with fade-in/out and a max-visible cap — zero UMG assets required.
# Automatically halts queue playback and prunes entries when players disconnect.
#
# UEFN Setup:
#   Call `ShowToast(Player, "Level Up!", "+250 Coins", NamedColors.Gold)` from
#   any script, or place `toast_example_device` with an optional Button Device.
# ============================================================================

ToastMaxVisible<public> : int = 3
ToastHoldSeconds<public> : float = 3.0
ToastFadeSeconds : float = 0.25
ToastFadeSteps : int = 6
ToastTopOffset : float = 90.0
ToastMinWidth : float = 420.0
ToastGap : float = 10.0
ToastAccentWidth : float = 6.0

ToastMessage<localizes>(Text : string) : message = "{Text}"

ToastClampOpacity(Value : float)<transacts> : type{_X : float where 0.0 <= _X, _X <= 1.0} =
    Clamped := Clamp(Value, 0.0, 1.0)
    if (Valid := type{_X : float where 0.0 <= _X, _X <= 1.0}[Clamped]):
        return Valid
    return 0.0

toast_card<internal> := class:
    Root : widget
    Background : color_block
    AccentBar : color_block
    TitleText : text_block
    BodyText : text_block

    SetAlpha(Alpha : float) : void =
        Background.SetOpacity(ToastClampOpacity(Alpha * 0.90))
        AccentBar.SetOpacity(ToastClampOpacity(Alpha))
        TitleText.SetTextOpacity(ToastClampOpacity(Alpha))
        TitleText.SetShadowOpacity(ToastClampOpacity(Alpha * 0.7))
        BodyText.SetTextOpacity(ToastClampOpacity(Alpha))
        BodyText.SetShadowOpacity(ToastClampOpacity(Alpha * 0.7))

    Fade(Owner : player, FromAlpha : float, ToAlpha : float)<suspends> : void =
        for (Step := 1..ToastFadeSteps):
            if (not Owner.IsActive[]):
                return
            Progress := (Step * 1.0) / (ToastFadeSteps * 1.0)
            SetAlpha(FromAlpha + (ToAlpha - FromAlpha) * Progress)
            Sleep(ToastFadeSeconds / (ToastFadeSteps * 1.0))

BuildToastCard<internal>(Title : string, Body : string, AccentColor : color) : toast_card =
    PanelColor := MakeColorFromSRGB(0.08, 0.09, 0.13)
    Background := color_block{DefaultColor := PanelColor}
    AccentBar := color_block{
        DefaultColor := AccentColor
        DefaultDesiredSize := vector2{X := ToastAccentWidth, Y := 1.0}
    }
    WidthSpacer := color_block{
        DefaultOpacity := 0.0
        DefaultDesiredSize := vector2{X := ToastMinWidth, Y := 1.0}
    }

    TitleBlock := text_block{
        DefaultText := ToastMessage(Title)
        DefaultTextColor := NamedColors.White
        DefaultShadowOffset := option{vector2{X := 1.5, Y := 1.5}}
        DefaultShadowColor := NamedColors.Black
    }
    BodyBlock := text_block{
        DefaultText := ToastMessage(Body)
        DefaultTextColor := AccentColor
        DefaultShadowOffset := option{vector2{X := 1.0, Y := 1.0}}
        DefaultShadowColor := NamedColors.Black
    }

    TextStack := stack_box:
        Orientation := orientation.Vertical
        Slots := array:
            stack_box_slot{Widget := TitleBlock, HorizontalAlignment := horizontal_alignment.Left}
            stack_box_slot{Widget := BodyBlock, HorizontalAlignment := horizontal_alignment.Left, Padding := margin{Top := 4.0}}

    Row := stack_box:
        Orientation := orientation.Horizontal
        Slots := array:
            stack_box_slot{Widget := AccentBar, VerticalAlignment := vertical_alignment.Fill}
            stack_box_slot{Widget := TextStack, Padding := margin{Left := 14.0, Right := 14.0, Top := 10.0, Bottom := 10.0}}

    Root := overlay:
        Slots := array:
            overlay_slot{Widget := Background, HorizontalAlignment := horizontal_alignment.Fill, VerticalAlignment := vertical_alignment.Fill}
            overlay_slot{Widget := WidthSpacer, HorizontalAlignment := horizontal_alignment.Left, VerticalAlignment := vertical_alignment.Top}
            overlay_slot{Widget := Row, HorizontalAlignment := horizontal_alignment.Left, VerticalAlignment := vertical_alignment.Fill}

    Card := toast_card{Root := Root, Background := Background, AccentBar := AccentBar, TitleText := TitleBlock, BodyText := BodyBlock}
    Card.SetAlpha(0.0)
    return Card

toast_entry<internal> := struct:
    Title : string
    Body : string
    AccentColor : color

player_toaster<internal> := class:
    Owner : player
    RootCanvas : canvas
    Column : stack_box
    var Queue : []toast_entry = array{}
    var VisibleCount : int = 0
    var IsPumping : logic = false
    var IsDisposed : logic = false

    Dispose() : void =
        set IsDisposed = true
        set Queue = array{}
        set IsPumping = false

    Enqueue(Entry : toast_entry) : void =
        if (IsDisposed? or not Owner.IsActive[]):
            return
        set Queue += array{Entry}
        if (not IsPumping?):
            set IsPumping = true
            spawn { PumpQueue() }

    PumpQueue()<suspends> : void =
        loop:
            if (IsDisposed? or not Owner.IsActive[]):
                set Queue = array{}
                set IsPumping = false
                break
            if (Queue.Length = 0):
                set IsPumping = false
                break
            if (VisibleCount < ToastMaxVisible, NextEntry := Queue[0], Remaining := Queue.Slice[1]):
                set Queue = Remaining
                set VisibleCount += 1
                spawn { DisplayCard(NextEntry) }
            Sleep(0.1)

    DisplayCard(Entry : toast_entry)<suspends> : void =
        if (IsDisposed? or not Owner.IsActive[]):
            set VisibleCount = Max(0, VisibleCount - 1)
            return

        Card := BuildToastCard(Entry.Title, Entry.Body, Entry.AccentColor)
        Column.AddWidget(stack_box_slot{
            Widget := Card.Root
            HorizontalAlignment := horizontal_alignment.Center
            Padding := margin{Top := ToastGap}
        })
        Card.Fade(Owner, 0.0, 1.0)
        if (not IsDisposed?, Owner.IsActive[]):
            Sleep(ToastHoldSeconds)
        if (not IsDisposed?, Owner.IsActive[]):
            Card.Fade(Owner, 1.0, 0.0)
        Column.RemoveWidget(Card.Root)
        set VisibleCount = Max(0, VisibleCount - 1)

var SessionToasters : weak_map(session, [player]player_toaster) = map{}

PruneInactiveToasters<internal>(Existing : [player]player_toaster) : [player]player_toaster =
    var Active : [player]player_toaster = map{}
    for (P -> Toaster : Existing):
        if (P.IsActive[], not Toaster.IsDisposed?):
            if (set Active[P] = Toaster) {}
        else:
            Toaster.Dispose()
    return Active

# Removes a player's toast HUD and halts any queued notifications.
RemovePlayerToaster<public>(Player : player) : void =
    if (ExistingMap := SessionToasters[GetSession()]):
        if (Toaster := ExistingMap[Player]):
            Toaster.Dispose()
            if (PlayerUI := GetPlayerUI[Player]):
                PlayerUI.RemoveWidget(Toaster.RootCanvas)
        var Remaining : [player]player_toaster = map{}
        for (P -> T : ExistingMap, P <> Player, P.IsActive[], not T.IsDisposed?):
            if (set Remaining[P] = T) {}
        if (set SessionToasters[GetSession()] = Remaining) {}

ShowToast<public>(Player : player, Title : string, Body : string, AccentColor : color) : void =
    if (not Player.IsActive[]):
        return
    Entry := toast_entry{Title := Title, Body := Body, AccentColor := AccentColor}
    if (Existing := SessionToasters[GetSession()][Player], not Existing.IsDisposed?):
        Existing.Enqueue(Entry)
    else if (PlayerUI := GetPlayerUI[Player]):
        Column := stack_box{Orientation := orientation.Vertical, Slots := array{}}
        RootCanvas := canvas:
            Slots := array:
                canvas_slot:
                    Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.0}, Maximum := vector2{X := 0.5, Y := 0.0}}
                    Alignment := vector2{X := 0.5, Y := 0.0}
                    Offsets := margin{Left := 0.0, Top := ToastTopOffset, Right := 0.0, Bottom := 0.0}
                    SizeToContent := true
                    Widget := Column
        PlayerUI.AddWidget(RootCanvas)

        NewToaster := player_toaster{Owner := Player, RootCanvas := RootCanvas, Column := Column}
        ExistingMap := PruneInactiveToasters(SessionToasters[GetSession()] or map{})
        if (set SessionToasters[GetSession()] = ConcatenateMaps(ExistingMap, map{Player => NewToaster})) {}
        NewToaster.Enqueue(Entry)

toast_example_device<public> := class(creative_device):

    @editable
    OptionalTestButton : ?button_device = false

    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{GetPlayspace().PlayerRemovedEvent().Subscribe(RemovePlayerToaster)}
        if (Btn := OptionalTestButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnTestPressed)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}

    OnTestPressed<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            ShowToast(Player, "Level Up!", "You reached Level 5 (+250 Coins)", NamedColors.Gold)
