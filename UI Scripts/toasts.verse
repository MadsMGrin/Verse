using { /Fortnite.com/Devices }
using { /Fortnite.com/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Colors }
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
# TOAST NOTIFICATIONS (PER-PLAYER VERSE UI BANNERS)
# ============================================================================
# Displays sleek, non-blocking notification banners at the top-center of a
# player's screen ("Level Up!", "Item Bought!", "Daily Reward Claimed!").
#
# Features:
#   - Stacked up to 3 visible at once; extras wait cleanly in a queue.
#   - Flicker-free fade in -> hold -> fade out using widget opacity.
#   - 100% pure Verse UI (no UMG Widget Blueprint required).
#
# UEFN Setup:
#   1. Drop this file into your project.
#   2. Call ShowToast(Player, "Title", "Body", NamedColors.Gold) from anywhere!
#   3. Optional: Place `toast_example_device` in your level and wire TestButton
#      to preview toasts in-game.
#
# Official Epic Documentation (In-Game UI in Verse):
#   https://dev.epicgames.com/documentation/en-us/uefn/creating-in-game-ui-in-verse
# ============================================================================

# Layout & timing constants — edit these to restyle every toast.
ToastMaxVisible<public> : int = 3
ToastHoldSeconds<public> : float = 3.0
ToastFadeSeconds : float = 0.25
ToastFadeSteps : int = 6
ToastTopOffset : float = 90.0       # Pixels below top edge (clears Fortnite's top HUD)
ToastMinWidth : float = 420.0
ToastGap : float = 10.0
ToastAccentWidth : float = 6.0

# Verse UI expects localizable `message` values for text_block.
ToastMessage<localizes>(Text : string) : message = "{Text}"

# Clamps any float to the 0.0..1.0 opacity range required by Verse UI widgets.
ToastClampOpacity(Value : float)<transacts> : type{_X : float where 0.0 <= _X, _X <= 1.0} =
    Clamped := Clamp(Value, 0.0, 1.0)
    if (Valid := type{_X : float where 0.0 <= _X, _X <= 1.0}[Clamped]):
        return Valid
    return 0.0

# Visual structure of one toast card:
#   +--+-------------------------------+
#   |  |  Title (white)                |
#   |  |  Body  (accent color)         |
#   +--+-------------------------------+
#   ^ accent bar
toast_card := class:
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

    Fade(FromAlpha : float, ToAlpha : float)<suspends> : void =
        for (Step := 1..ToastFadeSteps):
            Progress := (Step * 1.0) / (ToastFadeSteps * 1.0)
            SetAlpha(FromAlpha + (ToAlpha - FromAlpha) * Progress)
            Sleep(ToastFadeSeconds / (ToastFadeSteps * 1.0))

BuildToastCard(Title : string, Body : string, AccentColor : color) : toast_card =
    PanelColor := MakeColorFromSRGB(0.08, 0.09, 0.13)
    Background := color_block{DefaultColor := PanelColor}
    AccentBar := color_block{
        DefaultColor := AccentColor
        DefaultDesiredSize := vector2{X := ToastAccentWidth, Y := 1.0}
    }
    # Invisible spacer enforces a consistent minimum card width.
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

toast_entry := struct:
    Title : string
    Body : string
    AccentColor : color

# Manages the vertical stack and queue for a single player.
player_toaster := class:
    Column : stack_box
    var Queue : []toast_entry = array{}
    var VisibleCount : int = 0
    var IsPumping : logic = false

    Enqueue(Entry : toast_entry) : void =
        set Queue += array{Entry}
        if (not IsPumping?):
            set IsPumping = true
            spawn { PumpQueue() }

    PumpQueue()<suspends> : void =
        loop:
            if (Queue.Length = 0):
                set IsPumping = false
                break
            if (VisibleCount < ToastMaxVisible, NextEntry := Queue[0], Remaining := Queue.Slice[1]):
                set Queue = Remaining
                set VisibleCount += 1
                spawn { DisplayCard(NextEntry) }
            Sleep(0.1)

    DisplayCard(Entry : toast_entry)<suspends> : void =
        Card := BuildToastCard(Entry.Title, Entry.Body, Entry.AccentColor)
        Column.AddWidget(stack_box_slot{
            Widget := Card.Root
            HorizontalAlignment := horizontal_alignment.Center
            Padding := margin{Top := ToastGap}
        })
        Card.Fade(0.0, 1.0)
        Sleep(ToastHoldSeconds)
        Card.Fade(1.0, 0.0)
        Column.RemoveWidget(Card.Root)
        set VisibleCount -= 1

# Stores one toaster per player for the active session.
var SessionToasters : weak_map(session, [player]player_toaster) = map{}

# Call this from ANY Verse script to show a toast to a player!
ShowToast<public>(Player : player, Title : string, Body : string, AccentColor : color) : void =
    Entry := toast_entry{Title := Title, Body := Body, AccentColor := AccentColor}
    if (Existing := SessionToasters[GetSession()][Player]):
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

        NewToaster := player_toaster{Column := Column}
        ExistingMap := SessionToasters[GetSession()] or map{}
        if (set SessionToasters[GetSession()] = ConcatenateMaps(ExistingMap, map{Player => NewToaster})) {}
        NewToaster.Enqueue(Entry)

# Optional test device — wire a Button Device to preview toasts in-game.
toast_example_device := class(creative_device):

    @editable
    TestButton : button_device = button_device{}

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Toasts UI Script Started")
        TestButton.InteractedWithEvent.Subscribe(OnTestPressed)

    OnTestPressed(Agent : agent) : void =
        if (Player := player[Agent]):
            ShowToast(Player, "Level Up!", "You reached Level 5 (+250 Coins)", NamedColors.Gold)
