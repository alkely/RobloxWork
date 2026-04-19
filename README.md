# Escape Rod Wave (Roblox)

This repository contains a complete Roblox game script setup for **Escape Rod Wave**.

## Updated game loop
- Runners spawn in a **city environment** and race through varied obstacle segments.
- Each round, **1 random player is selected as Rod Wave**.
- Rod Wave can tag nearby runners to eliminate them.
- Runners activate checkpoints and push to the Arby's end zone.
- Winning at Arby's grants +1 Win and +50 Coins.

## Major gameplay updates
- Rod Wave speed is now **slightly slower** than before.
- Runner speed is **slightly faster** than Roblox default.
- New obstacle variety includes:
  - lava + balance beams
  - rotating spinner hazard
  - moving traffic cars
  - rooftop jumping section with hazards
- Map environment now includes roads, sidewalks, lamps, and buildings.

## Files
- `src/ServerScriptService/EscapeRodWave.server.lua`
  - Builds city map segments and diverse obstacle patterns.
  - Manages checkpoints, wins, coins, persistence, and world spawning.
  - Selects random Rod Wave player and applies role-based movement speed.
  - Handles runner tagging via Rod Wave proximity checks.
- `src/StarterPlayer/StarterPlayerScripts/Hud.client.lua`
  - Renders HUD with objective, checkpoint, and role status.
  - Displays role-change, checkpoint, and win flash messages.

## Roblox Studio setup
1. Open Roblox Studio and your place.
2. Create scripts in matching locations:
   - `ServerScriptService > EscapeRodWave.server.lua`
   - `StarterPlayer > StarterPlayerScripts > Hud.client.lua`
3. Paste this repository content into those scripts.
4. Enable API services in `Game Settings > Security` for DataStore testing.
5. Press **Play** to test.
