# Escape Rod Wave (Roblox)

This repository contains a complete Roblox game script setup for **Escape Rod Wave**.

## Game loop
- Start on spawn pad.
- Run across obstacle segments and activate checkpoints.
- Avoid lava and moving hazards.
- Avoid the **Rod Wave** chaser.
- Reach the **Arby's** platform to win.
- On win: gain +1 Win and +50 Coins, then restart from checkpoint 0.

## Files
- `src/ServerScriptService/EscapeRodWave.server.lua`
  - Procedurally builds the full map and hazards.
  - Creates the Arby's finish area and win pad.
  - Spawns and updates Rod Wave chaser behavior.
  - Handles checkpoints, respawn teleport, win/coin rewards.
  - Loads/saves Wins and Coins with DataStore.
  - Sends HUD updates through `RemoteEvent`.
- `src/StarterPlayer/StarterPlayerScripts/Hud.client.lua`
  - Builds a full in-game HUD.
  - Shows objective and checkpoint progression.
  - Displays win and checkpoint messages.

## Roblox Studio setup
1. Open Roblox Studio and your place.
2. Create scripts in the matching service locations:
   - `ServerScriptService > EscapeRodWave.server.lua`
   - `StarterPlayer > StarterPlayerScripts > Hud.client.lua`
3. Paste each file's content into the corresponding Studio script.
4. Press **Play** to test.

## Suggested next upgrades
- Add NPC face/mesh and audio for Rod Wave model.
- Replace generated blocks with custom-built map art.
- Add gamepasses (speed boost, revive token).
- Add rounds/timer and global leaderboards.
