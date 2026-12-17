using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

# By @GrinernCreates | Discord: @Grinern | YouTube & X: @GrinernCreates
# ============================================================================
# UNWRAPPING ?agent (OPTIONAL AGENT EXAMPLE)
# ============================================================================
# Several UEFN device events (such as `EliminationEvent` and `Timer.SuccessEvent`)
# pass an optional `?agent` instead of `agent` because the event may happen
# without a player instigator (e.g. storm or fall damage). Use `if (Agent := MaybeAgent?)`
# to safely unwrap it before calling device methods.
#
# UEFN Setup:
#   1. Place an Elimination Manager Device and an Item Granter Device.
#   2. Place this device and wire both references below.
# ============================================================================

maybe_agent_example_device := class(creative_device):

    @editable
    ElimManager : elimination_manager_device = elimination_manager_device{}

    @editable
    ItemGranter : item_granter_device = item_granter_device{}

    OnBegin<override>()<suspends> : void =
        ElimManager.EliminationEvent.Subscribe(OnElimination)

    OnElimination(MaybeAgent : ?agent) : void =
        if (Agent := MaybeAgent?):
            ItemGranter.CycleToNextItem(Agent)
