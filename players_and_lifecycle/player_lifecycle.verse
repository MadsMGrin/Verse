using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Fortnite.com/Game }
using { /Verse.org/Simulation }
using { /Verse.org/Verse }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PLAYER LIFECYCLE HUB
# ============================================================================
# Reusable session & player lifecycle hub. Tracks active players,
# join-in-progress (PlayerAddedEvent), eliminations, respawns (via optional
# Player Spawners or automatic character-state detection), and clean leave
# cleanup (PlayerRemovedEvent) through subscribeable events — so downstream
# scripts never leak per-player maps, subscriptions, or loops.
#
# UEFN Setup:
#   1. Place `player_lifecycle_device` in your island (no devices required).
#   2. Optional: assign `PlayerSpawners` for instant spawn/respawn detection
#      (if left empty, respawns are detected automatically via character state).
#   3. In any other device, add:
#        @editable Lifecycle : player_lifecycle_device = player_lifecycle_device{}
#      and subscribe to `PlayerJoinedEvent`, `PlayerEliminatedEvent`,
#      `PlayerRespawnedEvent`, and `PlayerLeftEvent` (or use
#      `SubscribePlayerJoined(OnJoined, ?ReplayExisting := true)` and
#      `race { Lifecycle.AwaitPlayerLeave(Player); YourLoop(Player) }`).
# ============================================================================

player_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:player) : void}

player_signal_handle<internal> := class(cancelable):
    Owner<public> : player_lifecycle_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

player_lifecycle_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []player_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:player) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := player_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        player_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : player) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []player_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

player_elimination_info<public> := struct:
    Victim<public> : player
    Eliminator<public> : ?player
    VictimEliminations<public> : int

elimination_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:player_elimination_info) : void}

elimination_signal_handle<internal> := class(cancelable):
    Owner<public> : elimination_lifecycle_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

elimination_lifecycle_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []elimination_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:player_elimination_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := elimination_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        elimination_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : player_elimination_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []elimination_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

player_lifecycle_record<internal> := class:
    Player<public> : player
    JoinedAtSeconds<public> : float = 0.0
    LeaveEvent<public> : event() = event(){}

    var IsAlive<public> : logic = true
    var HasLeft<public> : logic = false
    var EliminationCount<public> : int = 0
    var RespawnCount<public> : int = 0
    var WatchingRespawn<public> : logic = false
    var WaitingForCharacter<public> : logic = false
    var ElimSubscription<public> : ?cancelable = false
    var OwnedSubscriptions<public> : []cancelable = array{}

    CancelElimSubscription<public>()<transacts> : void =
        if (Handle := ElimSubscription?):
            Handle.Cancel()
            set ElimSubscription = false

    CancelAllSubscriptions<public>()<transacts> : void =
        CancelElimSubscription()
        Snapshot := OwnedSubscriptions
        set OwnedSubscriptions = array{}
        for (Handle : Snapshot):
            Handle.Cancel()

player_lifecycle_device<public> := class(creative_device):

    # Optional: assign Player Spawners for immediate respawn detection.
    # Leave empty to detect respawns automatically via fort_character state.
    @editable
    PlayerSpawners : []player_spawner_device = array{}

    # Poll interval used when waiting for a player's character or respawn.
    @editable
    RespawnPollIntervalSeconds : float = 0.2

    @editable
    DebugLog : logic = false

    PlayerJoinedEvent<public> : player_lifecycle_signal = player_lifecycle_signal{}
    PlayerEliminatedEvent<public> : elimination_lifecycle_signal = elimination_lifecycle_signal{}
    PlayerRespawnedEvent<public> : player_lifecycle_signal = player_lifecycle_signal{}
    PlayerLeftEvent<public> : player_lifecycle_signal = player_lifecycle_signal{}

    var TrackedPlayers<private> : [player]player_lifecycle_record = map{}
    var Subscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        Playspace := GetPlayspace()
        set Subscriptions += array{
            Playspace.PlayerAddedEvent().Subscribe(OnPlayerAdded),
            Playspace.PlayerRemovedEvent().Subscribe(OnPlayerRemoved)
        }

        for (Spawner : PlayerSpawners):
            set Subscriptions += array{Spawner.SpawnedEvent.Subscribe(OnPlayerSpawned)}

        for (ExistingPlayer : Playspace.GetPlayers()):
            RegisterPlayer(ExistingPlayer)

    OnEnd<override>() : void =
        for (Sub : Subscriptions):
            Sub.Cancel()
        set Subscriptions = array{}
        for (Player -> Record : TrackedPlayers):
            set Record.HasLeft = true
            Record.CancelAllSubscriptions()
            Record.LeaveEvent.Signal()
        set TrackedPlayers = map{}
        PlayerJoinedEvent.Clear()
        PlayerEliminatedEvent.Clear()
        PlayerRespawnedEvent.Clear()
        PlayerLeftEvent.Clear()

    # Subscribes to PlayerJoinedEvent and optionally replays already-active players
    # (prevents OnBegin race conditions between devices).
    SubscribePlayerJoined<public>(Callback : type {_(:player) : void}, ?ReplayExisting : logic = true) : cancelable =
        Handle := PlayerJoinedEvent.Subscribe(Callback)
        if (ReplayExisting?):
            Existing := GetActivePlayers()
            for (ActivePlayer : Existing):
                if (IsPlayerTracked[ActivePlayer]):
                    Callback(ActivePlayer)
        return Handle

    # Suspends until the given player leaves the session. Returns immediately if
    # the player is not currently tracked, so downstream `race` loops never hang.
    AwaitPlayerLeave<public>(Player : player)<suspends> : void =
        if (Record := TrackedPlayers[Player], not Record.HasLeft?):
            Record.LeaveEvent.Await()

    # Attaches any cancelable subscription to a tracked player so it is canceled
    # automatically when that player leaves. Cancels immediately if untracked.
    TrackPlayerSubscription<public>(Player : player, Handle : cancelable)<transacts> : logic =
        if (Record := TrackedPlayers[Player], not Record.HasLeft?):
            set Record.OwnedSubscriptions += array{Handle}
            return true
        Handle.Cancel()
        return false

    GetActivePlayers<public>()<transacts> : []player =
        var Result : []player = array{}
        for (TrackedPlayer -> Record : TrackedPlayers):
            if (not Record.HasLeft?):
                set Result += array{TrackedPlayer}
        return Result

    GetAlivePlayers<public>()<transacts> : []player =
        var Result : []player = array{}
        for (TrackedPlayer -> Record : TrackedPlayers):
            if (not Record.HasLeft?, Record.IsAlive?):
                set Result += array{TrackedPlayer}
        return Result

    GetActivePlayerCount<public>()<transacts> : int =
        TrackedPlayers.Length

    GetAlivePlayerCount<public>()<transacts> : int =
        var Count : int = 0
        for (Record : TrackedPlayers):
            if (not Record.HasLeft?, Record.IsAlive?):
                set Count += 1
        return Count

    IsPlayerTracked<public>(Player : player)<decides><transacts> : void =
        Record := TrackedPlayers[Player]
        not Record.HasLeft?

    IsPlayerAlive<public>(Player : player)<decides><transacts> : void =
        Record := TrackedPlayers[Player]
        not Record.HasLeft?
        Record.IsAlive?

    GetPlayerEliminationCount<public>(Player : player)<transacts> : int =
        if (Record := TrackedPlayers[Player]):
            return Record.EliminationCount
        return 0

    GetPlayerRespawnCount<public>(Player : player)<transacts> : int =
        if (Record := TrackedPlayers[Player]):
            return Record.RespawnCount
        return 0

    OnPlayerAdded<private>(JoiningPlayer : player) : void =
        RegisterPlayer(JoiningPlayer)

    OnPlayerSpawned<private>(Agent : agent) : void =
        if (Player := player[Agent]):
            if (Record := TrackedPlayers[Player]):
                if (not Record.HasLeft?):
                    if (not Record.IsAlive?):
                        if (Record.EliminationCount > 0):
                            HandlePlayerRespawned(Record)
                        else:
                            set Record.IsAlive = true
                            if (not Record.ElimSubscription?):
                                BindCharacterElimination(Record)
                    else if (not Record.ElimSubscription?):
                        BindCharacterElimination(Record)
            else:
                RegisterPlayer(Player)

    RegisterPlayer<private>(Player : player) : void =
        if (TrackedPlayers[Player]):
            return

        InitialAlive : logic = if (
            Player.IsActive[]
            Char := Player.GetFortCharacter[]
            Char.IsActive[]
            Char.GetHealth() > 0.0
        ) then true else false

        Record := player_lifecycle_record{
            Player := Player
            JoinedAtSeconds := GetSimulationElapsedTime()
            IsAlive := InitialAlive
        }
        if (set TrackedPlayers[Player] = Record) {}

        Bound := BindCharacterElimination(Record)
        if (not Bound?):
            set Record.WaitingForCharacter = true
            spawn { WaitForInitialCharacter(Record) }

        if (DebugLog?):
            Print("[player_lifecycle] Player joined (active: {TrackedPlayers.Length})")

        PlayerJoinedEvent.Emit(Player)

    BindCharacterElimination<private>(Record : player_lifecycle_record) : logic =
        if (Record.HasLeft?):
            return false
        Record.CancelElimSubscription()
        if (Char := Record.Player.GetFortCharacter[]):
            Handle := Char.EliminatedEvent().Subscribe(OnCharacterEliminated)
            set Record.ElimSubscription = option{Handle}
            return true
        return false

    WaitForInitialCharacter<private>(Record : player_lifecycle_record)<suspends> : void =
        PollStep := Max(0.05, RespawnPollIntervalSeconds)
        race:
            Record.LeaveEvent.Await()
            loop:
                if (Record.HasLeft?):
                    break
                Bound := BindCharacterElimination(Record)
                if (Bound?):
                    if (Char := Record.Player.GetFortCharacter[], Char.IsActive[], Char.GetHealth() > 0.0):
                        set Record.IsAlive = true
                    break
                Sleep(PollStep)
        set Record.WaitingForCharacter = false

    OnCharacterEliminated<private>(Result : elimination_result) : void =
        if (
            VictimAgent := Result.EliminatedCharacter.GetAgent[]
            VictimPlayer := player[VictimAgent]
            Record := TrackedPlayers[VictimPlayer]
        ):
            if (Record.HasLeft? or not Record.IsAlive?):
                return

            set Record.IsAlive = false
            set Record.EliminationCount += 1

            MaybeEliminator : ?player = if (
                KillerChar := Result.EliminatingCharacter?
                KillerAgent := KillerChar.GetAgent[]
                KillerPlayer := player[KillerAgent]
            ) then option{KillerPlayer} else false

            if (DebugLog?):
                Print("[player_lifecycle] Player eliminated (total: {Record.EliminationCount})")

            PlayerEliminatedEvent.Emit(player_elimination_info{
                Victim := VictimPlayer
                Eliminator := MaybeEliminator
                VictimEliminations := Record.EliminationCount
            })

            if (not Record.WatchingRespawn?):
                set Record.WatchingRespawn = true
                spawn { WatchForRespawn(Record) }

    WatchForRespawn<private>(Record : player_lifecycle_record)<suspends> : void =
        PollStep := Max(0.05, RespawnPollIntervalSeconds)
        race:
            Record.LeaveEvent.Await()
            block:
                Sleep(PollStep)
                loop:
                    if (Record.HasLeft? or Record.IsAlive?):
                        break
                    if (
                        Record.Player.IsActive[]
                        Char := Record.Player.GetFortCharacter[]
                        Char.IsActive[]
                        Char.GetHealth() > 0.0
                    ):
                        HandlePlayerRespawned(Record)
                        break
                    Sleep(PollStep)
        set Record.WatchingRespawn = false

    HandlePlayerRespawned<private>(Record : player_lifecycle_record) : void =
        if (Record.HasLeft? or Record.IsAlive?):
            return

        set Record.IsAlive = true
        set Record.WatchingRespawn = false
        set Record.RespawnCount += 1
        BindCharacterElimination(Record)

        if (DebugLog?):
            Print("[player_lifecycle] Player respawned (total: {Record.RespawnCount})")

        PlayerRespawnedEvent.Emit(Record.Player)

    OnPlayerRemoved<private>(LeavingPlayer : player) : void =
        if (Record := TrackedPlayers[LeavingPlayer]):
            set Record.HasLeft = true
            set Record.IsAlive = false
            set Record.WatchingRespawn = false
            set Record.WaitingForCharacter = false
            Record.CancelAllSubscriptions()

            var Remaining : [player]player_lifecycle_record = map{}
            for (Key -> Val : TrackedPlayers, Key <> LeavingPlayer):
                if (set Remaining[Key] = Val) {}
            set TrackedPlayers = Remaining

            Record.LeaveEvent.Signal()

            if (DebugLog?):
                Print("[player_lifecycle] Player left (active: {TrackedPlayers.Length})")

            PlayerLeftEvent.Emit(LeavingPlayer)
