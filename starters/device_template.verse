using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# CREATIVE DEVICE STARTER TEMPLATE
# ============================================================================
# Minimal, clean boilerplate for a new UEFN Verse device.
# Add only the `using` modules your script actually needs.
#
# UEFN Setup:
#   1. Duplicate this file and rename both the file and class name.
#   2. Build Verse Code, then drag the device into your island.
#   3. Wire your @editable devices in the Details panel.
# ============================================================================

device_template<public> := class(creative_device):

    @editable
    DebugLog : logic = false

    OnBegin<override>()<suspends> : void =
        if (DebugLog?):
            Print("[device_template] Started")
