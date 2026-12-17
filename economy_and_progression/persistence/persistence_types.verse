# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# PLAYER PERSISTENCE — DATA TYPES & STORAGE
# ============================================================================
# Defines the persistable player stats table, copy constructor, and stat key
# enum. Add new persistent stats here (remember: never remove or change types
# of already-published persistable fields in Fortnite!).
# ============================================================================

using { /Verse.org/Simulation }

# Persistable data stored per player across sessions.
player_stats_record<public> := class<final><persistable>:
    Money<public> : int = 0
    XP<public> : int = 0
    Eliminations<public> : int = 0

CopyPlayerStats<constructor><public>(Old : player_stats_record)<transacts> := player_stats_record:
    Money := Old.Money
    XP := Old.XP
    Eliminations := Old.Eliminations

# Module-scoped weak_map backed by UEFN Verse Persistence.
var PlayerStatsStorage : weak_map(player, player_stats_record) = map{}

player_stat_key<public> := enum:
    Money
    XP
    Eliminations

stat_operation<public> := enum:
    Increment
    Decrement
    Set

StatKeyToString<public>(Key : player_stat_key)<computes> : string =
    case (Key):
        player_stat_key.Money => "Money"
        player_stat_key.XP => "XP"
        player_stat_key.Eliminations => "Eliminations"
