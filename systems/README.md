# Plug-and-Play Systems (`systems/`)

Complete, self-contained gameplay systems designed to be dropped into any UEFN project by copying a **single subfolder**. Every system works zero-code straight from the UEFN Details panel, exposes `<public>` Verse signals & APIs for deeper wiring, and cleans up cleanly on `OnEnd()`.

[← Back to Main Catalog](../README.md)

> **Copy-Paste Tip**: Each system lives in its own folder with zero external dependencies on other scripts in this repo. Copy just the subfolder you want (e.g. `mystery_box/`) into your UEFN project's `Content/` directory and import it with `using { mystery_box }` (or keep the parent `systems/` folder and import `using { systems.mystery_box }`), build Verse, and drag the device in.
>
> **Persistence Note**: `obby_parkour` declares 1 module-scoped persistent `weak_map` (`ObbyProgressStorage`) to save Personal Bests across sessions. UEFN allows up to 6 persistent `weak_map`s per project.

---

## Systems Catalog

| Folder | Guide | What It Does | Minimum Devices Needed |
| --- | --- | --- | --- |
| [`crate_pickup_v2/`](crate_pickup_v2/README.md) | [Read Guide →](crate_pickup_v2/README.md) | Global-shared or per-player loot crates with weighted loot pools, keycard/cost locks, auto-snapped waypoints, FX & respawns | Button + Item Granter *(optional Beacon, Prop, Cost Checker, FX)* |
| [`koth_capture/`](koth_capture/README.md) | [Read Guide →](koth_capture/README.md) | Hardpoint / Domination capture point director with rotating hills, contested pause, rising flag props, team scoring & zero-UMG HUD | 1+ Center Prop or Beacon *(optional Flag Prop, Triggers, Audio)* |
| [`obby_parkour/`](obby_parkour/README.md) | [Read Guide →](obby_parkour/README.md) | Anti-skip checkpoint & speedrun system with instant fall-zone/elim respawn, persistent Personal Best, splits & zero-UMG HUD | Checkpoint Zones/Triggers *(optional Fall Zones, Markers, Buttons)* |
| [`mystery_box/`](mystery_box/README.md) | [Read Guide →](mystery_box/README.md) | Mystery Box / Pet Egg Hatcher with animated prop shake, weighted drops, luck scaling, per-player pity guarantee & rarity reveal HUD | Button + 2+ Item Granters *(optional Box Prop, Cost Checker, FX)* |
