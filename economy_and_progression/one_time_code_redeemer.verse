using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /Verse.org/Verse }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# ONE-TIME CODE REDEEMER (PERSISTENT CLAIMED-ID VALIDATOR)
# ============================================================================
# Persistent per-player claimed-ID validator backed by Verse Persistence.
# Guarantees each player can redeem a given code ID at most once across
# sessions, with optional case-insensitive matching, whitespace trimming,
# allow-list restriction, and zero-code button/reward wiring.
#
# Great for:
#   - Promo / creator codes
#   - Keypad & secret door puzzles
#   - Hidden collectible switches & easter eggs
#
# UEFN Setup:
#   1. Place `one_time_code_redeemer_device` in your island.
#   2. Optional zero-code mode: add entries to `ConfiguredCodes` with a
#      `CodeId`, an optional `OptionalTriggerButton` (e.g. a hidden switch),
#      and an `OptionalRewardGranter` / `OptionalOnRedeemedTrigger`.
#      Enable `RestrictToConfiguredCodes` if only listed codes should be valid.
#   3. Or call from Verse (works with any dynamic ID when
#      `RestrictToConfiguredCodes` is false):
#        Result := CodeRedeemer.TryRedeem(Player, "SECRET-42")
#        if (Result.Success?):
#            # Grant reward here
# ============================================================================

code_redeem_status<public> := enum:
    Redeemed
    AlreadyClaimed
    InvalidCode
    PlayerInactive

code_redeem_result<public> := struct:
    Success<public> : logic = false
    Status<public> : code_redeem_status = code_redeem_status.InvalidCode
    NormalizedCodeId<public> : string = ""
    TotalClaimed<public> : int = 0

code_redeem_event_info<public> := struct:
    Player<public> : player
    CodeId<public> : string
    Result<public> : code_redeem_result

one_time_code_entry<public> := class<concrete>:
    # Unique identifier for this code, puzzle, or collectible switch.
    @editable
    CodeId<public> : string = ""

    # Disable to temporarily block redemption without deleting the entry.
    @editable
    Enabled<public> : logic = true

    # Optional button (e.g. hidden switch or test button) that redeems this CodeId.
    @editable
    OptionalTriggerButton<public> : ?button_device = false

    # Optional item granter awarded on first successful redemption.
    @editable
    OptionalRewardGranter<public> : ?item_granter_device = false

    # Optional trigger fired with the redeeming player on first successful redemption.
    @editable
    OptionalOnRedeemedTrigger<public> : ?trigger_device = false

    # Optional trigger fired when a player tries to claim this code a second time.
    @editable
    OptionalOnAlreadyClaimedTrigger<public> : ?trigger_device = false

one_time_code_save := class<final><persistable>:
    # Maps normalized CodeId -> 1 once claimed by this player.
    ClaimedCodes : [string]int = map{}
    TotalClaims : int = 0

CopyOneTimeCodeSave<constructor>(Old : one_time_code_save)<transacts> := one_time_code_save:
    ClaimedCodes := Old.ClaimedCodes
    TotalClaims := Old.TotalClaims

var OneTimeCodeStorage : weak_map(player, one_time_code_save) = map{}

one_time_code_signal_entry<internal> := class:
    Id<public> : int
    Callback<public> : type {_(:code_redeem_event_info) : void}

one_time_code_signal_handle<internal> := class(cancelable):
    Owner<public> : one_time_code_signal
    TokenId<public> : int
    var Active<private> : logic = true

    Cancel<override>()<transacts> : void =
        if (Active?):
            set Active = false
            Owner.RemoveEntry(TokenId)

one_time_code_signal<public> := class:
    var NextId<private> : int = 1
    var Entries<private> : []one_time_code_signal_entry = array{}

    Subscribe<public>(Callback : type {_(:code_redeem_event_info) : void})<transacts> : cancelable =
        Token := NextId
        set NextId += 1
        Entry := one_time_code_signal_entry{Id := Token, Callback := Callback}
        set Entries += array{Entry}
        one_time_code_signal_handle{Owner := Self, TokenId := Token}

    Emit<internal>(Payload : code_redeem_event_info) : void =
        Snapshot := Entries
        for (Entry : Snapshot):
            Entry.Callback(Payload)

    RemoveEntry<internal>(TokenId : int)<transacts> : void =
        var Remaining : []one_time_code_signal_entry = array{}
        for (Entry : Entries):
            if (Entry.Id <> TokenId):
                set Remaining += array{Entry}
        set Entries = Remaining

    ListenerCount<public>()<transacts> : int =
        Entries.Length

    Clear<internal>()<transacts> : void =
        set Entries = array{}

one_time_code_button_binding<internal> := class:
    Owner<public> : one_time_code_redeemer_device
    CodeId<public> : string

    HandleInteracted<public>(Agent : agent) : void =
        Owner.TryRedeemAgent(Agent, CodeId)

IsCodeWhitespaceChar(C : char)<computes> : logic =
    case (C):
        ' ' => true
        '\t' => true
        '\r' => true
        '\n' => true
        _ => false

ToLowerAsciiChar(C : char)<computes> : char =
    case (C):
        'A' => 'a'
        'B' => 'b'
        'C' => 'c'
        'D' => 'd'
        'E' => 'e'
        'F' => 'f'
        'G' => 'g'
        'H' => 'h'
        'I' => 'i'
        'J' => 'j'
        'K' => 'k'
        'L' => 'l'
        'M' => 'm'
        'N' => 'n'
        'O' => 'o'
        'P' => 'p'
        'Q' => 'q'
        'R' => 'r'
        'S' => 's'
        'T' => 't'
        'U' => 'u'
        'V' => 'v'
        'W' => 'w'
        'X' => 'x'
        'Y' => 'y'
        'Z' => 'z'
        _ => C

# Pure helper for normalizing a code ID (optional whitespace trim + ASCII lowercasing).
NormalizeCodeString<public>(RawCode : string, IgnoreCase : logic, TrimSpaces : logic)<transacts> : string =
    var StartIdx : int = 0
    var EndIdx : int = RawCode.Length
    if (TrimSpaces?):
        loop:
            if (StartIdx >= EndIdx):
                break
            if (Ch := RawCode[StartIdx], IsCodeWhitespaceChar(Ch)?):
                set StartIdx += 1
            else:
                break
        loop:
            if (EndIdx <= StartIdx):
                break
            if (Ch := RawCode[EndIdx - 1], IsCodeWhitespaceChar(Ch)?):
                set EndIdx -= 1
            else:
                break

    var Out : string = ""
    var Index : int = StartIdx
    loop:
        if (Index >= EndIdx):
            break
        if (Ch := RawCode[Index]):
            OutChar :=
                if (IgnoreCase?):
                    ToLowerAsciiChar(Ch)
                else:
                    Ch
            set Out += array{OutChar}
        set Index += 1
    return Out

one_time_code_redeemer_device<public> := class(creative_device):

    # If true, "SECRET", "secret", and "Secret" are treated as the same code ID.
    @editable
    CaseInsensitive : logic = true

    # If true, leading and trailing spaces/tabs/newlines are stripped before matching.
    @editable
    TrimWhitespace : logic = true

    # If true, only enabled entries in `ConfiguredCodes` can be redeemed.
    # Leave false to allow any non-empty ID passed from Verse (e.g. dynamic puzzle/collectible IDs).
    @editable
    RestrictToConfiguredCodes : logic = false

    # Optional catalog of codes with per-code buttons, item granters, and triggers.
    @editable
    ConfiguredCodes : []one_time_code_entry = array{}

    # Optional global triggers fired on any redemption outcome.
    @editable
    OptionalGlobalRedeemedTrigger : ?trigger_device = false

    @editable
    OptionalGlobalAlreadyClaimedTrigger : ?trigger_device = false

    @editable
    OptionalGlobalInvalidTrigger : ?trigger_device = false

    @editable
    DebugLog : logic = false

    # Fired whenever a player successfully redeems a code for the first time.
    OnCodeRedeemed<public> : one_time_code_signal = one_time_code_signal{}

    # Fired whenever a redemption attempt is rejected (duplicate, invalid, or inactive player).
    OnRedeemRejected<public> : one_time_code_signal = one_time_code_signal{}

    var ButtonSubscriptions<private> : []cancelable = array{}

    OnBegin<override>()<suspends> : void =
        for (Entry : ConfiguredCodes):
            if (Btn := Entry.OptionalTriggerButton?):
                Binding := one_time_code_button_binding{Owner := Self, CodeId := Entry.CodeId}
                Sub := Btn.InteractedWithEvent.Subscribe(Binding.HandleInteracted)
                set ButtonSubscriptions += array{Sub}

    OnEnd<override>() : void =
        for (Sub : ButtonSubscriptions):
            Sub.Cancel()
        set ButtonSubscriptions = array{}
        OnCodeRedeemed.Clear()
        OnRedeemRejected.Clear()

    # Normalizes a raw code string using this device's CaseInsensitive and TrimWhitespace settings.
    NormalizeCodeId<public>(RawCode : string)<transacts> : string =
        NormalizeCodeString(RawCode, CaseInsensitive, TrimWhitespace)

    # Attempts to redeem `CodeId` for `Player`, persisting the claim across sessions.
    # Rejects empty/invalid codes and duplicate claims by the same player.
    TryRedeem<public>(Player : player, CodeId : string) : code_redeem_result =
        Normalized := NormalizeCodeId(CodeId)
        if (Normalized.Length = 0):
            return RejectRedeem(Player, Normalized, code_redeem_status.InvalidCode, 0, false)

        if (not Player.IsActive[]):
            return RejectRedeem(Player, Normalized, code_redeem_status.PlayerInactive, 0, false)

        MaybeEntry := FindConfiguredEntry(Normalized)
        if (Entry := MaybeEntry?):
            if (not Entry.Enabled?):
                return RejectRedeem(Player, Normalized, code_redeem_status.InvalidCode, GetClaimedCount(Player), false)
        else if (RestrictToConfiguredCodes?):
            return RejectRedeem(Player, Normalized, code_redeem_status.InvalidCode, GetClaimedCount(Player), false)

        Save := OneTimeCodeStorage[Player] or one_time_code_save{}
        if ((Save.ClaimedCodes[Normalized] or 0) = 1):
            return RejectRedeem(Player, Normalized, code_redeem_status.AlreadyClaimed, Save.TotalClaims, MaybeEntry)

        UpdatedMap := ConcatenateMaps(Save.ClaimedCodes, map{Normalized => 1})
        NewTotal := Save.TotalClaims + 1
        UpdatedSave := one_time_code_save:
            ClaimedCodes := UpdatedMap
            TotalClaims := NewTotal
            CopyOneTimeCodeSave<constructor>(Save)

        if (Player.IsActive[], set OneTimeCodeStorage[Player] = UpdatedSave):
            Result := code_redeem_result{
                Success := true
                Status := code_redeem_status.Redeemed
                NormalizedCodeId := Normalized
                TotalClaimed := NewTotal
            }
            if (Entry := MaybeEntry?):
                if (Granter := Entry.OptionalRewardGranter?):
                    Granter.GrantItem(Player)
                if (Trig := Entry.OptionalOnRedeemedTrigger?):
                    Trig.Trigger(Player)
            if (GlobalTrig := OptionalGlobalRedeemedTrigger?):
                GlobalTrig.Trigger(Player)
            if (DebugLog?):
                Print("[one_time_code_redeemer] Redeemed '{Normalized}' (total claimed: {NewTotal})")
            OnCodeRedeemed.Emit(code_redeem_event_info{Player := Player, CodeId := Normalized, Result := Result})
            return Result

        return RejectRedeem(Player, Normalized, code_redeem_status.PlayerInactive, Save.TotalClaims, false)

    # Convenience wrapper for Creative Device events that pass an `agent`.
    TryRedeemAgent<public>(Agent : agent, CodeId : string) : code_redeem_result =
        if (Player := player[Agent]):
            return TryRedeem(Player, CodeId)
        return code_redeem_result{
            Success := false
            Status := code_redeem_status.PlayerInactive
            NormalizedCodeId := NormalizeCodeId(CodeId)
            TotalClaimed := 0
        }

    # Returns true if `Player` has already claimed `CodeId`.
    HasClaimed<public>(Player : player, CodeId : string)<transacts> : logic =
        Normalized := NormalizeCodeId(CodeId)
        if (Normalized.Length = 0):
            return false
        if (Player.IsActive[], Save := OneTimeCodeStorage[Player]):
            if ((Save.ClaimedCodes[Normalized] or 0) = 1):
                return true
        return false

    # Returns total number of distinct codes `Player` has redeemed.
    GetClaimedCount<public>(Player : player)<transacts> : int =
        if (Player.IsActive[], Save := OneTimeCodeStorage[Player]):
            return Save.TotalClaims
        return 0

    # Returns all normalized code IDs currently persisted as claimed for `Player`.
    GetClaimedCodes<public>(Player : player)<transacts> : []string =
        var Out : []string = array{}
        if (Player.IsActive[], Save := OneTimeCodeStorage[Player]):
            for (Key -> Val : Save.ClaimedCodes, Val = 1):
                set Out += array{Key}
        return Out

    # Returns true if `CodeId` matches an enabled entry in `ConfiguredCodes`.
    IsCodeConfigured<public>(CodeId : string)<transacts> : logic =
        Normalized := NormalizeCodeId(CodeId)
        if (Entry := FindConfiguredEntry(Normalized)?, Entry.Enabled?):
            return true
        return false

    # Removes a single claimed code from `Player`'s persistent record (useful for testing/admin).
    RevokeClaim<public>(Player : player, CodeId : string) : logic =
        Normalized := NormalizeCodeId(CodeId)
        if (Normalized.Length = 0 or not Player.IsActive[]):
            return false
        if (Save := OneTimeCodeStorage[Player]):
            if ((Save.ClaimedCodes[Normalized] or 0) <> 1):
                return false
            var Filtered : [string]int = map{}
            var Count : int = 0
            for (Key -> Val : Save.ClaimedCodes, Key <> Normalized, Val = 1):
                set Filtered = ConcatenateMaps(Filtered, map{Key => 1})
                set Count += 1
            UpdatedSave := one_time_code_save:
                ClaimedCodes := Filtered
                TotalClaims := Count
                CopyOneTimeCodeSave<constructor>(Save)
            if (Player.IsActive[], set OneTimeCodeStorage[Player] = UpdatedSave):
                if (DebugLog?):
                    Print("[one_time_code_redeemer] Revoked '{Normalized}' (remaining: {Count})")
                return true
        return false

    # Clears all claimed codes for `Player` (useful for QA/reset flows).
    ResetPlayerClaims<public>(Player : player) : logic =
        if (not Player.IsActive[]):
            return false
        Fresh := one_time_code_save{}
        if (Player.IsActive[], set OneTimeCodeStorage[Player] = Fresh):
            if (DebugLog?):
                Print("[one_time_code_redeemer] Reset all claims for player")
            return true
        return false

    FindConfiguredEntry<private>(NormalizedCode : string)<transacts> : ?one_time_code_entry =
        for (Entry : ConfiguredCodes):
            if (NormalizeCodeId(Entry.CodeId) = NormalizedCode):
                return option{Entry}
        return false

    RejectRedeem<private>(
        Player : player,
        NormalizedCode : string,
        Reason : code_redeem_status,
        TotalClaimed : int,
        MaybeEntry : ?one_time_code_entry
    ) : code_redeem_result =
        Result := code_redeem_result{
            Success := false
            Status := Reason
            NormalizedCodeId := NormalizedCode
            TotalClaimed := TotalClaimed
        }
        case (Reason):
            code_redeem_status.AlreadyClaimed =>
                if (Entry := MaybeEntry?, Trig := Entry.OptionalOnAlreadyClaimedTrigger?):
                    Trig.Trigger(Player)
                if (GlobalTrig := OptionalGlobalAlreadyClaimedTrigger?):
                    GlobalTrig.Trigger(Player)
                if (DebugLog?):
                    Print("[one_time_code_redeemer] Rejected duplicate claim for '{NormalizedCode}'")
            code_redeem_status.InvalidCode =>
                if (GlobalTrig := OptionalGlobalInvalidTrigger?):
                    GlobalTrig.Trigger(Player)
                if (DebugLog?):
                    Print("[one_time_code_redeemer] Rejected invalid code '{NormalizedCode}'")
            code_redeem_status.PlayerInactive =>
                if (DebugLog?):
                    Print("[one_time_code_redeemer] Rejected '{NormalizedCode}': player inactive")
            _ => {}
        OnRedeemRejected.Emit(code_redeem_event_info{Player := Player, CodeId := NormalizedCode, Result := Result})
        return Result
