using { /Fortnite.com/Devices }
using { /Verse.org/Random }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# RANDOM EVENT / CINEMATIC RUNNER (DATA-DRIVEN)
# ============================================================================
# Triggers a random Cinematic Sequence (and optional Timer) from an editable
# array when activated, with uniform anti-repeat selection and clean lockout
# while an event is running. Add or remove events right in the UEFN Details
# panel — zero code changes required.
#
# UEFN Setup:
#   1. Place a Conditional Button Device (or trigger) -> assign `TriggerButton`.
#   2. Add entries to `Events` (each with a Cinematic Sequence & duration).
#   3. Place this device and wire the array in the Details panel.
# ============================================================================

random_event_entry<public> := class<concrete>:
    @editable
    EventName<public> : string = "Event"

    @editable
    Sequence<public> : cinematic_sequence_device = cinematic_sequence_device{}

    @editable
    OptionalTimer<public> : ?timer_device = false

    @editable
    DurationSeconds<public> : float = 10.0

random_event_runner_device<public> := class(creative_device):

    @editable
    TriggerButton : conditional_button_device = conditional_button_device{}

    @editable
    Events : []random_event_entry = array{}

    @editable
    AvoidImmediateRepeat : logic = true

    @editable
    DebugLog : logic = false

    # Signaled with the picked event index whenever a random event begins.
    EventStartedEvent<public> : event(int) = event(int){}

    var IsEventRunning<private> : logic = false
    var LastEventIndex<private> : int = -1
    var Subscriptions<private> : []cancelable = array{}
    var CancelRunEvent<private> : event() = event(){}

    OnBegin<override>()<suspends> : void =
        set Subscriptions += array{TriggerButton.ActivatedEvent.Subscribe(OnTriggered)}

    OnEnd<override>() : void =
        CancelRunEvent.Signal()
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        set IsEventRunning = false

    # Programmatically triggers a random event if none is currently running.
    TryTriggerRandomEvent<public>() : logic =
        if (IsEventRunning? or Events.Length = 0):
            return false
        set IsEventRunning = true
        TriggerButton.Disable()
        spawn { RunRandomEvent() }
        return true

    # Returns true while an event is currently playing.
    IsRunning<public>()<transacts> : logic =
        IsEventRunning

    OnTriggered<private>(Agent : agent) : void =
        TryTriggerRandomEvent()

    RunRandomEvent<private>()<suspends> : void =
        PickedIndex := PickEventIndex()
        if (Entry := Events[PickedIndex]):
            set LastEventIndex = PickedIndex
            EventStartedEvent.Signal(PickedIndex)
            if (DebugLog?):
                Print("[random_event_runner] Starting {Entry.EventName} ({Entry.DurationSeconds}s)")
            Entry.Sequence.Play()
            if (Timer := Entry.OptionalTimer?):
                Timer.Reset()
                Timer.Start()
            race:
                CancelRunEvent.Await()
                Sleep(Max(0.5, Entry.DurationSeconds))
            Entry.Sequence.GoToEndAndStop()
            if (Timer := Entry.OptionalTimer?):
                Timer.Reset()

        TriggerButton.Enable()
        set IsEventRunning = false

    # Uniform draw over all entries excluding `LastEventIndex` when `AvoidImmediateRepeat` is true.
    PickEventIndex<private>()<transacts> : int =
        if (Events.Length <= 1):
            return 0
        if (AvoidImmediateRepeat?, LastEventIndex >= 0, LastEventIndex < Events.Length):
            Raw := GetRandomInt(0, Events.Length - 2)
            if (Raw >= LastEventIndex):
                return Raw + 1
            return Raw
        return GetRandomInt(0, Events.Length - 1)
