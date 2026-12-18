using { /Fortnite.com/Devices }
using { /Fortnite.com/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Colors }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PROGRESS BAR HUD WIDGET (PURE VERSE UI)
# ============================================================================
# Reusable pure-Verse HUD progress bar for XP, stamina, boss HP, capture
# meters, shield charge, or loading bars — zero UMG assets required.
#
# Key features:
#   - 3-line API: `Bar.SetProgress(Player, Current, Max, "Boss HP")`
#   - Safe 0..1 clamping (handles <= 0 max, negative values, and NaN safely)
#   - Smooth animated fill transitions without widget duplication or task leaks
#   - Optional color thresholds (e.g. <= 25% Crimson, <= 55% Gold, else Green)
#   - Automatic `PlayerRemovedEvent` cleanup (no orphaned per-player widgets)
#
# UEFN Setup:
#   1. Place `progress_bar_hud_device` in your island and customize size,
#      screen anchor/offset, colors, and optional `ColorThresholds`.
#   2. Reference it from any Verse script (`@editable BossBar : progress_bar_hud_device`)
#      and call `BossBar.SetProgress(Player, CurrentHP, MaxHP, "Boss HP")`.
#   3. Optional: assign `OptionalDemoButton` to cycle sample values in-game
#      with zero extra code.
# ============================================================================

ProgressBarMessage<localizes>(Text : string) : message = "{Text}"

ProgressBarClampOpacity(Value : float)<transacts> : type{_X : float where 0.0 <= _X, _X <= 1.0} =
    Clamped := Clamp(Value, 0.0, 1.0)
    if (Valid := type{_X : float where 0.0 <= _X, _X <= 1.0}[Clamped]):
        return Valid
    return 0.0

# Safely computes a normalized 0.0..1.0 progress fraction.
# Returns 0.0 if MaxValue <= 0.0 or if either input is NaN.
ClampProgressFraction<public>(Current : float, MaxValue : float)<transacts> : float =
    if (MaxValue <= 0.0):
        return 0.0
    Ratio := Current / MaxValue
    if (Ratio <= 0.0):
        return 0.0
    if (Ratio >= 1.0):
        return 1.0
    if (Ratio > 0.0 and Ratio < 1.0):
        return Ratio
    return 0.0

progress_bar_color_threshold<public> := class<concrete>:
    # Fill color applies when progress fraction is <= MaxFraction (0.0..1.0).
    @editable
    MaxFraction<public> : float = 0.25

    @editable
    BarColor<public> : color = NamedColors.Crimson

player_progress_bar_widget<internal> := class:
    RootCanvas<public> : canvas
    FillBlock<public> : color_block
    LabelBlock<public> : text_block
    ValueBlock<public> : text_block
    BarWidth<public> : float
    BarHeight<public> : float
    var DisplayedFraction<public> : float = 0.0
    var TargetFraction<public> : float = 0.0
    var IsAnimating<public> : logic = false
    var IsDisposed<public> : logic = false

    ApplyVisual(Fraction : float, FillColor : color) : void =
        Clamped := ClampProgressFraction(Fraction, 1.0)
        set DisplayedFraction = Clamped
        FillBlock.SetColor(FillColor)
        if (Clamped <= 0.001):
            FillBlock.SetDesiredSize(vector2{X := 0.0, Y := BarHeight})
            FillBlock.SetVisibility(widget_visibility.Hidden)
        else:
            FillWidth := Max(1.0, BarWidth * Clamped)
            FillBlock.SetDesiredSize(vector2{X := FillWidth, Y := BarHeight})
            FillBlock.SetVisibility(widget_visibility.Visible)

    SetTexts(Label : string, ValueText : string) : void =
        LabelBlock.SetText(ProgressBarMessage(Label))
        ValueBlock.SetText(ProgressBarMessage(ValueText))
        if (ValueText = ""):
            ValueBlock.SetVisibility(widget_visibility.Collapsed)
        else:
            ValueBlock.SetVisibility(widget_visibility.Visible)

    SetVisible(Visible : logic) : void =
        if (Visible?):
            RootCanvas.SetVisibility(widget_visibility.Visible)
        else:
            RootCanvas.SetVisibility(widget_visibility.Hidden)

# Standalone controller class — can be instantiated directly inside any device
# (remember to call `RemovePlayer(LeavingPlayer)` on `PlayerRemovedEvent`),
# or used via `progress_bar_hud_device` below.
progress_bar_hud<public> := class:

    BarWidth<public> : float = 380.0
    BarHeight<public> : float = 22.0
    AnchorPosition<public> : vector2 = vector2{X := 0.5, Y := 0.0}
    Alignment<public> : vector2 = vector2{X := 0.5, Y := 0.0}
    ScreenOffset<public> : vector2 = vector2{X := 0.0, Y := 42.0}

    DefaultFillColor<public> : color = NamedColors.DodgerBlue
    TrackBackgroundColor<public> : color = color{R := 0.06, G := 0.07, B := 0.10}
    FrameBackgroundColor<public> : color = color{R := 0.10, G := 0.12, B := 0.16}
    LabelTextColor<public> : color = NamedColors.White
    ColorThresholds<public> : []progress_bar_color_threshold = array{}

    SmoothTransitionSeconds<public> : float = 0.2
    ShowNumericReadout<public> : logic = true
    ShowAsPercent<public> : logic = false

    var BarsByPlayer<private> : [player]player_progress_bar_widget = map{}

    # Sets progress using raw Current / MaxValue values and displays Label.
    # Creates the player's HUD widget once and updates it in place on subsequent calls.
    SetProgress<public>(Player : player, Current : float, MaxValue : float, Label : string) : void =
        if (not Player.IsActive[]):
            return
        Fraction := ClampProgressFraction(Current, MaxValue)
        ValueText := FormatReadout(Current, MaxValue, Fraction)
        UpdatePlayerBar(Player, Fraction, Label, ValueText)

    # Sets progress directly from a normalized 0.0..1.0 fraction.
    SetProgressFraction<public>(Player : player, Fraction : float, Label : string) : void =
        if (not Player.IsActive[]):
            return
        Clamped := ClampProgressFraction(Fraction, 1.0)
        var ValueText : string = ""
        if (ShowNumericReadout?):
            if (Pct := Round[Clamped * 100.0]):
                set ValueText = "{Pct}%"
        UpdatePlayerBar(Player, Clamped, Label, ValueText)

    # Hides the player's bar without destroying it (preserves smooth state).
    Hide<public>(Player : player) : void =
        if (Bar := BarsByPlayer[Player]):
            Bar.SetVisible(false)

    # Shows an existing hidden bar for Player.
    Show<public>(Player : player) : void =
        if (Bar := BarsByPlayer[Player]):
            Bar.SetVisible(true)

    # Returns the player's current target progress fraction (0.0..1.0).
    GetProgress<public>(Player : player)<transacts><decides> : float =
        Bar := BarsByPlayer[Player]
        Bar.TargetFraction

    # Removes the player's HUD widget and frees all tracked state.
    # Wire this to `GetPlayspace().PlayerRemovedEvent()`.
    RemovePlayer<public>(Player : player) : void =
        if (Bar := BarsByPlayer[Player]):
            set Bar.IsDisposed = true
            set Bar.IsAnimating = false
            if (Player.IsActive[], PlayerUI := GetPlayerUI[Player]):
                PlayerUI.RemoveWidget(Bar.RootCanvas)
            var Remaining : [player]player_progress_bar_widget = map{}
            for (Key -> Value : BarsByPlayer, Key <> Player):
                if (set Remaining[Key] = Value) {}
            set BarsByPlayer = Remaining

    # Removes all player progress bars managed by this controller.
    RemoveAll<public>() : void =
        Snapshot := BarsByPlayer
        for (Player -> Bar : Snapshot):
            set Bar.IsDisposed = true
            set Bar.IsAnimating = false
            if (Player.IsActive[], PlayerUI := GetPlayerUI[Player]):
                PlayerUI.RemoveWidget(Bar.RootCanvas)
        set BarsByPlayer = map{}

    UpdatePlayerBar<private>(Player : player, Fraction : float, Label : string, ValueText : string) : void =
        if (Existing := BarsByPlayer[Player]):
            Existing.SetTexts(Label, ValueText)
            Existing.SetVisible(true)
            set Existing.TargetFraction = Fraction
            if (SmoothTransitionSeconds <= 0.0):
                Existing.ApplyVisual(Fraction, ResolveFillColor(Fraction))
            else if (not Existing.IsAnimating?):
                set Existing.IsAnimating = true
                spawn { AnimateBar(Player, Existing) }
        else if (PlayerUI := GetPlayerUI[Player]):
            NewBar := BuildBarWidget(Label, ValueText)
            set NewBar.TargetFraction = Fraction
            NewBar.ApplyVisual(Fraction, ResolveFillColor(Fraction))
            PlayerUI.AddWidget(NewBar.RootCanvas)
            if (set BarsByPlayer[Player] = NewBar) {}

    AnimateBar<private>(Player : player, Bar : player_progress_bar_widget)<suspends> : void =
        StepSeconds := 0.033
        Duration := Max(0.05, SmoothTransitionSeconds)
        Alpha := Clamp((StepSeconds * 4.0) / Duration, 0.08, 1.0)
        loop:
            if (Bar.IsDisposed? or not Player.IsActive[]):
                set Bar.IsAnimating = false
                break
            Delta := Bar.TargetFraction - Bar.DisplayedFraction
            if (Abs(Delta) <= 0.002):
                Bar.ApplyVisual(Bar.TargetFraction, ResolveFillColor(Bar.TargetFraction))
                set Bar.IsAnimating = false
                break
            NextFraction := Bar.DisplayedFraction + Delta * Alpha
            Bar.ApplyVisual(NextFraction, ResolveFillColor(NextFraction))
            Sleep(StepSeconds)

    ResolveFillColor<private>(Fraction : float)<transacts> : color =
        var BestColor : color = DefaultFillColor
        var BestThreshold : float = 2.0
        for (Threshold : ColorThresholds):
            if (Fraction <= Threshold.MaxFraction and Threshold.MaxFraction < BestThreshold):
                set BestThreshold = Threshold.MaxFraction
                set BestColor = Threshold.BarColor
        return BestColor

    FormatReadout<private>(Current : float, MaxValue : float, Fraction : float)<transacts> : string =
        if (not ShowNumericReadout?):
            return ""
        if (ShowAsPercent?):
            if (Pct := Round[Fraction * 100.0]):
                return "{Pct}%"
            return "0%"
        SafeCurrent := Max(0.0, Current)
        SafeMax := Max(0.0, MaxValue)
        if (RoundedCurrent := Round[SafeCurrent], RoundedMax := Round[SafeMax]):
            return "{RoundedCurrent} / {RoundedMax}"
        return ""

    BuildBarWidget<private>(InitialLabel : string, InitialValue : string) : player_progress_bar_widget =
        SafeWidth := Max(40.0, BarWidth)
        SafeHeight := Max(6.0, BarHeight)

        FrameBackground := color_block{
            DefaultColor := FrameBackgroundColor
            DefaultOpacity := ProgressBarClampOpacity(0.88)
        }
        TrackBackground := color_block{
            DefaultColor := TrackBackgroundColor
            DefaultOpacity := ProgressBarClampOpacity(0.95)
            DefaultDesiredSize := vector2{X := SafeWidth, Y := SafeHeight}
        }
        FillBlock := color_block{
            DefaultColor := DefaultFillColor
            DefaultOpacity := ProgressBarClampOpacity(1.0)
            DefaultDesiredSize := vector2{X := 0.0, Y := SafeHeight}
        }

        LabelBlock := text_block{
            DefaultText := ProgressBarMessage(InitialLabel)
            DefaultTextColor := LabelTextColor
            DefaultShadowOffset := option{vector2{X := 1.5, Y := 1.5}}
            DefaultShadowColor := NamedColors.Black
        }
        ValueBlock := text_block{
            DefaultText := ProgressBarMessage(InitialValue)
            DefaultTextColor := LabelTextColor
            DefaultShadowOffset := option{vector2{X := 1.5, Y := 1.5}}
            DefaultShadowColor := NamedColors.Black
        }
        if (InitialValue = ""):
            ValueBlock.SetVisibility(widget_visibility.Collapsed)

        HeaderRow := overlay:
            Slots := array:
                overlay_slot{
                    Widget := LabelBlock
                    HorizontalAlignment := horizontal_alignment.Left
                    VerticalAlignment := vertical_alignment.Center
                }
                overlay_slot{
                    Widget := ValueBlock
                    HorizontalAlignment := horizontal_alignment.Right
                    VerticalAlignment := vertical_alignment.Center
                }

        BarTrack := overlay:
            Slots := array:
                overlay_slot{
                    Widget := TrackBackground
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill
                }
                overlay_slot{
                    Widget := FillBlock
                    HorizontalAlignment := horizontal_alignment.Left
                    VerticalAlignment := vertical_alignment.Fill
                }

        ContentStack := stack_box:
            Orientation := orientation.Vertical
            Slots := array:
                stack_box_slot{
                    Widget := HeaderRow
                    HorizontalAlignment := horizontal_alignment.Fill
                    Padding := margin{Bottom := 6.0}
                }
                stack_box_slot{
                    Widget := BarTrack
                    HorizontalAlignment := horizontal_alignment.Fill
                }

        PanelRoot := overlay:
            Slots := array:
                overlay_slot{
                    Widget := FrameBackground
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill
                }
                overlay_slot{
                    Widget := ContentStack
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill
                    Padding := margin{Left := 12.0, Right := 12.0, Top := 8.0, Bottom := 10.0}
                }

        RootCanvas := canvas:
            Slots := array:
                canvas_slot{
                    Anchors := anchors{Minimum := AnchorPosition, Maximum := AnchorPosition}
                    Alignment := Alignment
                    Offsets := margin{Left := ScreenOffset.X, Top := ScreenOffset.Y, Right := 0.0, Bottom := 0.0}
                    SizeToContent := true
                    Widget := PanelRoot
                }

        return player_progress_bar_widget{
            RootCanvas := RootCanvas
            FillBlock := FillBlock
            LabelBlock := LabelBlock
            ValueBlock := ValueBlock
            BarWidth := SafeWidth
            BarHeight := SafeHeight
        }

progress_bar_hud_device<public> := class(creative_device):

    @editable
    BarWidth : float = 380.0

    @editable
    BarHeight : float = 22.0

    # Screen anchor (0.0..1.0). Default (0.5, 0.0) = top-center.
    @editable
    AnchorPosition : vector2 = vector2{X := 0.5, Y := 0.0}

    # Widget pivot alignment (0.0..1.0). Default (0.5, 0.0) = centered horizontally, top-aligned.
    @editable
    Alignment : vector2 = vector2{X := 0.5, Y := 0.0}

    # Pixel offset from AnchorPosition.
    @editable
    ScreenOffset : vector2 = vector2{X := 0.0, Y := 42.0}

    @editable
    DefaultFillColor : color = NamedColors.DodgerBlue

    @editable
    TrackBackgroundColor : color = color{R := 0.06, G := 0.07, B := 0.10}

    @editable
    FrameBackgroundColor : color = color{R := 0.10, G := 0.12, B := 0.16}

    @editable
    LabelTextColor : color = NamedColors.White

    # Optional color thresholds (e.g. MaxFraction 0.25 -> Crimson, 0.55 -> Gold).
    # Evaluated from lowest threshold up; order in the array does not matter.
    @editable
    ColorThresholds : []progress_bar_color_threshold = array{}

    # Duration in seconds for smooth fill interpolation (0.0 = instant).
    @editable
    SmoothTransitionSeconds : float = 0.2

    @editable
    ShowNumericReadout : logic = true

    # When ShowNumericReadout is true: false = "75 / 100", true = "75%".
    @editable
    ShowAsPercent : logic = false

    # Optional button to preview/cycle sample progress values with zero extra code.
    @editable
    OptionalDemoButton : ?button_device = false

    @editable
    DebugLog : logic = false

    var HudController<private> : ?progress_bar_hud = false
    var DemoStepByPlayer<private> : [player]int = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        EnsureController()
        set Subscriptions += array{GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerRemoved)}
        if (Btn := OptionalDemoButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnDemoButtonPressed)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        ClearAll()
        set DemoStepByPlayer = map{}

    # 3-line API: updates (or creates once) the player's HUD progress bar.
    SetProgress<public>(Player : player, Current : float, MaxValue : float, Label : string) : void =
        Controller := EnsureController()
        Controller.SetProgress(Player, Current, MaxValue, Label)
        if (DebugLog?):
            Clamped := ClampProgressFraction(Current, MaxValue)
            Print("[progress_bar_hud] SetProgress '{Label}' -> {Clamped}")

    # Updates (or creates once) the player's HUD progress bar from a 0.0..1.0 fraction.
    SetProgressFraction<public>(Player : player, Fraction : float, Label : string) : void =
        Controller := EnsureController()
        Controller.SetProgressFraction(Player, Fraction, Label)

    # Hides the player's progress bar without destroying its widget.
    Hide<public>(Player : player) : void =
        if (Controller := HudController?):
            Controller.Hide(Player)

    # Shows a previously hidden progress bar for Player.
    Show<public>(Player : player) : void =
        if (Controller := HudController?):
            Controller.Show(Player)

    # Returns the player's current target progress fraction (0.0..1.0).
    GetProgress<public>(Player : player)<transacts><decides> : float =
        Controller := HudController?
        Controller.GetProgress[Player]

    # Removes the player's progress bar widget and frees tracked state.
    ClearPlayer<public>(Player : player) : void =
        if (Controller := HudController?):
            Controller.RemovePlayer(Player)

    # Removes all player progress bar widgets managed by this device.
    ClearAll<public>() : void =
        if (Controller := HudController?):
            Controller.RemoveAll()

    EnsureController<private>() : progress_bar_hud =
        if (Existing := HudController?):
            return Existing
        Created := progress_bar_hud{
            BarWidth := BarWidth
            BarHeight := BarHeight
            AnchorPosition := AnchorPosition
            Alignment := Alignment
            ScreenOffset := ScreenOffset
            DefaultFillColor := DefaultFillColor
            TrackBackgroundColor := TrackBackgroundColor
            FrameBackgroundColor := FrameBackgroundColor
            LabelTextColor := LabelTextColor
            ColorThresholds := ColorThresholds
            SmoothTransitionSeconds := SmoothTransitionSeconds
            ShowNumericReadout := ShowNumericReadout
            ShowAsPercent := ShowAsPercent
        }
        set HudController = option{Created}
        return Created

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        if (Controller := HudController?):
            Controller.RemovePlayer(LeavingPlayer)
        var Remaining : [player]int = map{}
        for (Key -> Value : DemoStepByPlayer, Key <> LeavingPlayer):
            if (set Remaining[Key] = Value) {}
        set DemoStepByPlayer = Remaining

    OnDemoButtonPressed<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            Samples := array{100.0, 75.0, 50.0, 20.0, 0.0}
            CurrentStep := DemoStepByPlayer[Player] or 0
            if (SampleValue := Samples[CurrentStep]):
                SetProgress(Player, SampleValue, 100.0, "Boss HP")
            NextStep :=
                if (CurrentStep + 1 >= Samples.Length):
                    0
                else:
                    CurrentStep + 1
            if (set DemoStepByPlayer[Player] = NextStep) {}
