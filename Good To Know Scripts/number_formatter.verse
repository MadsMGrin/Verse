using { /Fortnite.com/Devices }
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
# NUMBER FORMATTER (1250 -> "1.3K", 4500000 -> "4.5M", ... up to Vigintillion)
# ============================================================================
# Great for simulators, tycoons, scoreboards, and HUD currency counters where
# long numbers like "14500000" are hard for players to read at a glance.
#
# Functions:
#   - FormatShortNumber(Amount : int)   -> "1.3K", "4.5M", "12B", "-5.4K"
#   - FormatShortFloat(Amount : float)  -> Same, supports HUGE numbers past int64
#                                          (all the way up to Vg = 10^63!)
#   - FormatWithCommas(Amount : int)    -> "1,250", "4,500,000"
#
# UEFN Setup:
#   No devices or assets required. Drop this file into your project and call
#   FormatShortNumber(Coins), FormatShortFloat(HugeCoins), or FormatWithCommas(Coins).
# ============================================================================

# Suffix scale (each step is x1,000):
#   K   = Thousand (10^3)       M   = Million (10^6)        B   = Billion (10^9)
#   T   = Trillion (10^12)      Qa  = Quadrillion (10^15)   Qi  = Quintillion (10^18)
#   Sx  = Sextillion (10^21)    Sp  = Septillion (10^24)    Oc  = Octillion (10^27)
#   No  = Nonillion (10^30)     Dc  = Decillion (10^33)     Ud  = Undecillion (10^36)
#   Dd  = Duodecillion (10^39)  Td  = Tredecillion (10^42)  Qad = Quattuordecillion (10^45)
#   Qid = Quindecillion (10^48) Sxd = Sexdecillion (10^51)  Spd = Septendecillion (10^54)
#   Ocd = Octodecillion (10^57) Nod = Novemdecillion (10^60) Vg = Vigintillion (10^63)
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

# Converts an integer into a compact string with suffix (up to Quintillion for int64).
FormatShortNumber<public>(Amount : int)<transacts> : string =
    return FormatShortFloat(Amount * 1.0)

# Converts a float into a compact string with suffix — use this for simulators/tycoons
# with huge numbers that exceed Verse's 64-bit integer limit (~9.2 Qi).
# Examples:
#   850.0        -> "850"
#   1250.0       -> "1.3K"
#   999960.0     -> "1M"      (handles rounding up cleanly!)
#   4500000.0    -> "4.5M"
#   1.5e33       -> "1.5Dc"
FormatShortFloat<public>(Amount : float)<transacts> : string =
    # Handle negative numbers cleanly.
    var Scaled : float = Amount
    var Sign : string = ""
    if (Amount < 0.0):
        set Scaled = -Amount
        set Sign = "-"

    if (Scaled < 1000.0):
        Whole := Round[Scaled] or 0
        return "{Sign}{Whole}"

    # Divide by 1000 until the value is below 1000 (or we reach the largest suffix).
    var SuffixIndex : int = 0
    loop:
        if (Scaled < 1000.0 or SuffixIndex >= NumberSuffixes.Length - 1):
            break
        set Scaled /= 1000.0
        set SuffixIndex += 1

    # Round to 1 decimal place (in tenths).
    var Tenths : int = Round[Scaled * 10.0] or 0

    # Edge case: 999.96K rounds to 1000.0K -> promote to 1M.
    if (Tenths >= 10000 and SuffixIndex < NumberSuffixes.Length - 1):
        set Tenths = Round[Scaled / 100.0] or 0
        set SuffixIndex += 1

    WholePart := Quotient[Tenths, 10] or 0
    DecimalPart := Mod[Tenths, 10] or 0

    # Omit ".0" and omit decimals once the whole part has 3 digits (e.g. "125K" instead of "125.4K").
    DecimalText :=
        if (DecimalPart = 0 or WholePart >= 100):
            ""
        else:
            ".{DecimalPart}"

    Suffix := NumberSuffixes[SuffixIndex] or ""
    return "{Sign}{WholePart}{DecimalText}{Suffix}"

# Formats an integer with thousands commas.
# Examples:
#   950     -> "950"
#   1250    -> "1,250"
#   4500000 -> "4,500,000"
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

        # Pad 3-digit group with leading zeros (e.g. 5 -> "005").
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

# Optional test device to preview formatted output in the Output Log.
number_formatter_example := class(creative_device):

    OnBegin<override>()<suspends> : void =
        Print("@GrinernCreates Number Formatter Examples:")
        Print("Short:  1250 -> {FormatShortNumber(1250)} | 4500000 -> {FormatShortNumber(4500000)} | 999960 -> {FormatShortNumber(999960)}")
        Print("Huge:   1.5e24 -> {FormatShortFloat(1500000000000000000000000.0)} | 2.4e33 -> {FormatShortFloat(2400000000000000000000000000000000.0)}")
        Print("Commas: 1250 -> {FormatWithCommas(1250)} | 4500000 -> {FormatWithCommas(4500000)}")
