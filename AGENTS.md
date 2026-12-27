# Survive the Night — Antigravity Agent Instructions

## Project Identity
- **Game**: Survive the Night (Roblox 1–6 player co-op forest survival)
- **Published Place IDs**:
  - **Lobby** (`Survive The Night`): `90620116842428`
  - **Forest** (`Forest`): `114549224382765`

## Hard UI & Design Rules
1. **Language**: All in-game UI text, prompts, labels, notifications, and modals MUST be in **English**.
2. **Unified Font**: Use `Enum.Font.FredokaOne` across every UI element in both Lobby and Forest.
3. **Mobile-Safe UI**:
   - Always use ASCII `"X"` (never Unicode `✕`) on close buttons so mobile FredokaOne renders properly.
   - Use responsive `UIScale` (`attachResponsiveScale`) + `AnchorPoint` so HUD and modals never overflow on mobile landscape screens.
4. **Camera Zoom**: Keep `CameraMaxZoomDistance = 68` and `CameraMinZoomDistance = 4` in both places.
5. **Amethyst Currency**: Stored in `DataStoreService` (`SurviveTheNight_PlayerData_v1`). Lobby uses `ReplicatedStorage.AmethystIconId` (`StringValue`) to point to the uploaded `assets/Amethyst_Icon.png` asset ID.

## Workflow
- Edit Luau scripts inside `src/lobby/` and `src/forest/`.
- Run `python3 tools/rebuild_places.py` to inject changes directly into `places/*.rbxlx` (or use Rojo with `lobby.project.json` / `default.project.json`).
- Open the updated `.rbxlx` in Roblox Studio and Publish Overwrite (`Alt + Shift + P`) to the matching Place.

## Next Features Roadmap
1. ~~Apply equipped Lobby Class perks inside `Forest` via `TeleportData`~~ *(Implemented: 3-level cumulative Quest Progression for all 5 classes — Survivor 30/80, Lumberjack 40/100, Medic 70/180 [450 Amethyst, 9s/8s/7s revive, 25% revive HP, +15 medicine heal, starter Bandages/Medkit], Hunter 100/200 [Sword/Spear/Knife/Blade specialization, 100 Amethyst to switch], Soldier 75/190; default revive = 10s / 5% HP)*
2. ~~Add 3 Zombie types (`Walker`, `Runner` Night 3-5 w/ 80 HP, `Brute` Night 7-13) + Night 50 & Night 100 Bosses + gunshot sound aggro (100 studs).~~ *(Implemented + proximity Boss HP Bar within 500-700 studs + zombies damage all PlayerStructures)*
3. ~~Add tiered crafting & survival houses + all 6 harder endings with Hints modal.~~ *(Implemented: Starter Hand [Crafting Table, Campfire, Torch] vs Table [Wood/Stone Pickaxe & Spear, Iron Axe, Wood Fence, Wood/Stone/Iron Houses — universal item & structure HP]; Scavenge-only Flashlight & Medicine; distant random-spawn items for all 6 endings incl. Lab Bunker Radio Blueprint, random-riverbank Hidden Boat, and in-game Escape Hints modal `H`)*
4. ~~Wire `TopUpModal` Amethyst packs to Roblox `MarketplaceService` Developer Products.~~ *(Implemented with idempotent `ProcessReceipt` — remember to paste your 4 Developer Product IDs into `TOPUP_PACKS` in `LobbyEconomyServer.server.luau` later)*
