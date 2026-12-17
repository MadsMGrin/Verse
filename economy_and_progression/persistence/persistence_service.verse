using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PLAYER PERSISTENCE — SERVICE API
# ============================================================================
# Clean, beginner-friendly API for initializing, reading, modifying, and
# resetting persistent player stats. Supports Increment, Decrement (clamped
# at 0 by default), and Set on every stat key.
# ============================================================================

player_persistence_service<public> := class<concrete>:

    # Ensures a player has a save record when joining the session.
    InitializePlayer<public>(Player : player) : void =
        if (Player.IsActive[], not PlayerStatsStorage[Player]):
            if (set PlayerStatsStorage[Player] = player_stats_record{}) {}

    # Resets all persisted stats for a player back to defaults.
    ResetPlayer<public>(Player : player) : void =
        if (Player.IsActive[]):
            if (set PlayerStatsStorage[Player] = player_stats_record{}) {}

    # Reads the full record for an agent; fails if player is inactive or uninitialized.
    GetRecord<public>(Agent : agent)<decides><transacts> : player_stats_record =
        Player := player[Agent]
        Player.IsActive[]
        PlayerStatsStorage[Player]

    # Reads a single stat integer (returns 0 if player is uninitialized).
    GetStat<public>(Agent : agent, Key : player_stat_key)<transacts> : int =
        if (Record := GetRecord[Agent]):
            case (Key):
                player_stat_key.Money => Record.Money
                player_stat_key.XP => Record.XP
                player_stat_key.Eliminations => Record.Eliminations
        else:
            0

    # Applies Increment, Decrement, or Set to any stat key and persists immediately.
    ModifyStat<public>(Agent : agent, Key : player_stat_key, Op : stat_operation, Amount : int, ?ClampAtZero : logic = true) : int =
        if (Player := player[Agent], Player.IsActive[]):
            Current := PlayerStatsStorage[Player] or player_stats_record{}
            OldVal := GetStat(Agent, Key)
            RawNext :=
                case (Op):
                    stat_operation.Increment => OldVal + Amount
                    stat_operation.Decrement => OldVal - Amount
                    stat_operation.Set => Amount
            NextVal :=
                if (ClampAtZero?):
                    Max(0, RawNext)
                else:
                    RawNext

            Updated :=
                case (Key):
                    player_stat_key.Money =>
                        player_stats_record:
                            Money := NextVal
                            CopyPlayerStats<constructor>(Current)
                    player_stat_key.XP =>
                        player_stats_record:
                            XP := NextVal
                            CopyPlayerStats<constructor>(Current)
                    player_stat_key.Eliminations =>
                        player_stats_record:
                            Eliminations := NextVal
                            CopyPlayerStats<constructor>(Current)

            if (set PlayerStatsStorage[Player] = Updated) {}
            return NextVal
        return 0
