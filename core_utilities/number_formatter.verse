using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# LARGE NUMBER & CURRENCY FORMATTER
# ============================================================================
# Formats big simulator/tycoon numbers cleanly for HUDs and leaderboards:
#   - FormatShortNumber(1250)     -> "1.3K"
#   - FormatShortNumber(4500000)  -> "4.5M"
#   - FormatShortFloat(1.5e24)    -> "1.5Sp"
#   - FormatWithCommas(4500000)   -> "4,500,000"
#
# UEFN Setup:
#   No devices required. Drop this file in your project and call any function.
# ============================================================================

NumberSuffixes : []string = array:
    ""
    "K"
    "M"
    "B"
    "T"
    "Qa"
    "Qi"
    "Sx"
    "Sp"
    "Oc"
    "No"
    "Dc"
    "Ud"
    "Dd"
    "Td"
    "Qad"
    "Qid"
    "Sxd"
    "Spd"
    "Ocd"
    "Nod"
    "Vg"

FormatShortNumber<public>(Amount : int)<transacts> : string =
    return FormatShortFloat(Amount * 1.0)

FormatShortFloat<public>(Amount : float)<transacts> : string =
    if (not Amount.IsFinite[]):
        return "0"

    var Scaled : float = Amount
    var Sign : string = ""
    if (Amount < 0.0):
        set Scaled = -Amount
        set Sign = "-"

    if (Scaled < 1000.0):
        Whole := Floor[Scaled] or 0
        if (Whole = 0):
            return "0"
        return "{Sign}{Whole}"

    var SuffixIndex : int = 0
    loop:
        if (Scaled < 1000.0 or SuffixIndex >= NumberSuffixes.Length - 1):
            break
        set Scaled /= 1000.0
        set SuffixIndex += 1

    var Tenths : int = Floor[Scaled * 10.0 + 0.5] or 0
    if (Tenths >= 10000 and SuffixIndex < NumberSuffixes.Length - 1):
        set Tenths = Floor[Scaled / 100.0 + 0.5] or 0
        set SuffixIndex += 1

    WholePart := Quotient[Tenths, 10] or 0
    DecimalPart := Mod[Tenths, 10] or 0

    DecimalText :=
        if (DecimalPart = 0 or WholePart >= 100):
            ""
        else:
            ".{DecimalPart}"

    Suffix := NumberSuffixes[SuffixIndex] or ""
    return "{Sign}{WholePart}{DecimalText}{Suffix}"

FormatWithCommas<public>(Amount : int)<transacts> : string =
    var Remaining : int = Amount
    var Sign : string = ""
    if (Amount < 0):
        set Remaining = -Amount
        set Sign = "-"

    if (Remaining < 1000):
        return "{Sign}{Remaining}"

    var Result : string = ""
    loop:
        if (Remaining < 1000):
            set Result = "{Remaining}{Result}"
            break

        Group := Mod[Remaining, 1000] or 0
        PaddedGroup :=
            if (Group < 10):
                "00{Group}"
            else if (Group < 100):
                "0{Group}"
            else:
                "{Group}"

        set Result = ",{PaddedGroup}{Result}"
        set Remaining = Quotient[Remaining, 1000] or 0

    return "{Sign}{Result}"

number_formatter_example<public> := class(creative_device):

    @editable
    RunExampleOnStart : logic = false

    OnBegin<override>()<suspends> : void =
        if (RunExampleOnStart?):
            Print("[number_formatter] 1250 -> {FormatShortNumber(1250)} | 4500000 -> {FormatWithCommas(4500000)}")
