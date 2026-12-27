# Survive the Night (Roblox Project — Antigravity Workspace)

A 1–6 player co-op forest survival game for Roblox with two connected Places: **Lobby** and **Forest**.

## Folder Structure
- `AGENTS.md` — Project rules, PlaceIds, and roadmap automatically read by Antigravity.
- `src/lobby/` — All Luau scripts for the Lobby place (`LobbyEconomyServer`, `PartyZoneServer`, `LobbyClient`).
- `src/forest/` — All Luau scripts for the Forest place (`ForestGenerator`, `DayNightCycle`, `ZombieSpawner`, `Resources`, `Revive`, `WeaponsAndCrafting`, `Endings`, `GameClient`, `DownedClient`).
- `places/` — Ready-to-open Roblox Studio files (`SurviveTheNight_Lobby_v8.rbxlx`, `SurviveTheNight_Forest_v6.rbxlx`).
- `assets/Amethyst_Icon.png` — Transparent cartoon Amethyst currency icon.
- `tools/rebuild_places.py` — Injects edited `.luau` files from `src/` back into `places/*.rbxlx`.
- `lobby.project.json` & `default.project.json` — Rojo sync configs.
- `docs/GAME_DESIGN_PLAN.md` — Full game design specification.

## Quick Start in Antigravity
1. Unzip and open the `SurviveTheNight/` folder in **Antigravity**.
2. Ask Antigravity to edit any script in `src/lobby/` or `src/forest/`.
3. Run `python3 tools/rebuild_places.py` to update the `.rbxlx` files in `places/`.
4. Open the updated `.rbxlx` in Roblox Studio and press `Alt + Shift + P` to publish.
