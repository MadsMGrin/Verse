# Starters & Beginner References (`starters/`)

Clean starter boilerplate and beginner-friendly Verse patterns for creating new UEFN Creative Devices.

[← Back to Main Catalog](../README.md)

---

## Files in This Folder

| File | Device Class | Summary | Required Devices |
| --- | --- | --- | --- |
| [`device_template.verse`](device_template.verse) | `device_template` | Minimal, clean boilerplate for a new UEFN Creative Device | None |
| [`maybe_agent_example.verse`](maybe_agent_example.verse) | `maybe_agent_example_device` | Beginner reference showing how to safely unwrap `?agent` device events | Elimination Manager, Item Granter |

---

## 1. Creative Device Template (`device_template.verse`)

Minimal starting point for any new Verse device with only the essential `using` imports and a gated `DebugLog` flag.

### Wiring Steps
1. Duplicate `device_template.verse` and rename both the file and class name.
2. Add your `@editable` device references and logic inside `OnBegin<override>()<suspends>`.
3. In UEFN: **Verse -> Build Verse Code**, drag your device into the island, and assign references in the Details panel.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `DebugLog` | `logic` | `false` | Enables gated debug prints when `true` |

---

## 2. Unwrapping `?agent` Example (`maybe_agent_example.verse`)

Several UEFN device events (such as `elimination_manager_device.EliminationEvent` and `timer_device.SuccessEvent`) pass an optional `?agent` because the event can occur without a player instigator (e.g., storm or fall damage). This script shows the idiomatic `if (Agent := MaybeAgent?)` unwrap pattern.

### UEFN Devices
- **Required**: `elimination_manager_device` (`ElimManager`), `item_granter_device` (`ItemGranter`)

### Wiring Steps
1. Place an **Elimination Manager Device** and an **Item Granter Device**.
2. Place `maybe_agent_example_device` and assign `ElimManager` and `ItemGranter`.

### `@editable` Options
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `ElimManager` | `elimination_manager_device` | `elimination_manager_device{}` | Fires `EliminationEvent` with `?agent` |
| `ItemGranter` | `item_granter_device` | `item_granter_device{}` | Cycles to and grants the next item to the unwrapped `agent` |

### Copy-Paste Pattern
```verse
OnElimination(MaybeAgent : ?agent) : void =
    if (Agent := MaybeAgent?):
        ItemGranter.CycleToNextItem(Agent)
```
