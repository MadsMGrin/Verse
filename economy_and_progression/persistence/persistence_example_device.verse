using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PLAYER PERSISTENCE — EXAMPLE DEVICE
# ============================================================================
# Drop-in demo wiring 4 buttons to test Increment, Decrement, Set, and Read
# against `player_persistence_service`.
#
# UEFN Setup:
#   1. Place this device in your island.
#   2. Optional: place up to 4 Button Devices and assign them below to test
#      saving/loading Money across sessions.
# ============================================================================

persistence_example_device<public> := class(creative_device):

    @editable
    OptionalIncrementButton : ?button_device = false

    @editable
    OptionalDecrementButton : ?button_device = false

    @editable
    OptionalSetButton : ?button_device = false

    @editable
    OptionalShowStatsButton : ?button_device = false

    StatsService<public> : player_persistence_service = player_persistence_service{}

    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        Playspace := GetPlayspace()
        for (Player : Playspace.GetPlayers()):
            StatsService.InitializePlayer(Player)
        set Subscriptions += array{Playspace.PlayerAddedEvent().Subscribe(StatsService.InitializePlayer)}

        if (Btn := OptionalIncrementButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnIncrement)}
        if (Btn := OptionalDecrementButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnDecrement)}
        if (Btn := OptionalSetButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnSet)}
        if (Btn := OptionalShowStatsButton?):
            set Subscriptions += array{Btn.InteractedWithEvent.Subscribe(OnShowStats)}

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}

    OnIncrement<private>(Agent : agent) : void =
        NewVal := StatsService.ModifyStat(Agent, player_stat_key.Money, stat_operation.Increment, 25)
        Print("[persistence] Money -> {NewVal}")

    OnDecrement<private>(Agent : agent) : void =
        NewVal := StatsService.ModifyStat(Agent, player_stat_key.Money, stat_operation.Decrement, 10)
        Print("[persistence] Money -> {NewVal}")

    OnSet<private>(Agent : agent) : void =
        NewVal := StatsService.ModifyStat(Agent, player_stat_key.Money, stat_operation.Set, 500)
        Print("[persistence] Money -> {NewVal}")

    OnShowStats<private>(Agent : agent) : void =
        Money := StatsService.GetStat(Agent, player_stat_key.Money)
        XP := StatsService.GetStat(Agent, player_stat_key.XP)
        Elims := StatsService.GetStat(Agent, player_stat_key.Eliminations)
        Print("[persistence] Money={Money} | XP={XP} | Elims={Elims}")
