# Survive the Night — Game Design Plan

## Core Loop (4 min/day)
- **Day (2m 20s)**: Gather sticks/stones/berries, chop trees with Axe, mine rocks with Pickaxe, scavenge scrap & guns, explore POIs.
- **Dusk (20s)**: Sky shifts, warning phase.
- **Night (1m 20s)**: Zombies spawn (`4 + night*2 + players*2`, max 40 active) and persist into daytime at 50% speed and 40-stud vision.

## Published Places
- **Lobby (`90620116842428`)**: Circular weathered forest camp, Class Shop cabin with purple Trigger Pad, 4 yellow Teleport Zones (free movement inside + red `Exit` button, 1–6 player selector, 30s countdown / 5s when full, fade-to-black `Teleport...`), Amethyst currency (`DataStoreService`), Classes & Achievements UI.
- **Forest (`114549224382765`)**: 3,500-stud circular procedural 3D Terrain (`WriteVoxels`: hills, ridged mountains, irregular gullies/pits, winding river, ponds, tall grass `GrassLength=0.85`, 360° mountain rim + invisible barrier), random player spawns, Sprint + Stamina, click-to-hit Axe/Pickaxe harvesting, 1-tap `E` sticks/stones/berries (30–60s cooldown, 1–3 berries), 60s Downed bar, 5s Game Over with `Lobby` & `Play Again`.

## Planned 6 Endings
1. **Rescue Signal**: Repair Radio Tower (3 parts) + defend Helipad for 1 night.
2. **River Escape**: Repair boat at River Dock (2 fuel + paddle).
3. **Walk Out**: Collect 4 map pieces and reach highway before dark.
4. **The Origin**: 2 keycards in villages -> Lab Bunker sample.
5. **Burn the Nest (Secret)**: Follow zombie trail to giant tree, burn with 5 fuel at night.
6. **Forest Survivor** *(Implemented)*: Survive 100 nights.
