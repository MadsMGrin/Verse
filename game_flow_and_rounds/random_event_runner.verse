using { /Fortnite.com/Devices }
using { /Verse.org/Random }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# RANDOM EVENT RUNNER (ARRAY-DRIVEN, ANTI-REPEAT)
# ============================================================================
# Picks a random event from an @editable list when triggered, plays its
# Cinematic Sequence and optional Timer for `DurationSeconds`, disables the
# trigger button while active, and re-enables cleanly afterward.
#
# UEFN Setup:
#   1. Place a Conditional Button Device -> assign `TriggerButton`.
#   2. Add as many entries as you want to `Events` (each with its own Sequence,
#      optional Timer, and `DurationSeconds`).
# ============================================================================

random_event_entry := class<concrete>:
    @editable
    EventName : string = "Event"

    @editable
    Sequence : cinematic_sequence_device = cinematic_sequence_device{}

    @editable
    OptionalTimer : ?timer_device = false

    @editable
    DurationSeconds : float = 60.0

random_event_runner_device := class(creative_device):

    @editable
    TriggerButton : conditional_button_device = conditional_button_device{}

    @editable
    Events : []random_event_entry = array{}

    @editable
    AvoidImmediateRepeat : logic = true

    @editable
    DebugLog : logic = false

    var IsEventRunning : logic = false
    var LastEventIndex : int = -1

    OnBegin<override>()<suspends> : void =
        TriggerButton.ActivatedEvent.Subscribe(OnTriggered)

    OnTriggered(Agent : agent) : void =
        if (IsEventRunning? or Events.Length = 0):
            return
        set IsEventRunning = true
        TriggerButton.Disable()
        spawn { RunRandomEvent() }

    RunRandomEvent()<suspends> : void =
        PickedIndex := PickEventIndex()
        if (Entry := Events[PickedIndex]):
            set LastEventIndex = PickedIndex
            if (DebugLog?):
                Print("[random_event_runner] Starting {Entry.EventName} ({Entry.DurationSeconds}s)")
            Entry.Sequence.Play()
            if (Timer := Entry.OptionalTimer?):
                Timer.Start()
            Sleep(Max(0.5, Entry.DurationSeconds))
            Entry.Sequence.GoToEndAndStop()

        TriggerButton.Enable()
        set IsEventRunning = false

    PickEventIndex()<transacts> : int =
        if (Events.Length <= 1):
            return 0
        var Index : int = GetRandomInt(0, Events.Length - 1)
        if (AvoidImmediateRepeat?, Index = LastEventIndex):
            set Index = Mod[Index + 1, Events.Length] or 0
        return Index
