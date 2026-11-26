# MTG Secret Win Conditions

A Tabletop Simulator Commander house-rule objective controller.

## Modes
- **Random**: one random condition and a single optional reroll.
- **Choose from 3**: three unique offered conditions, keep one, no rerolls.

The system prevents duplicate assignments within a game. Objectives are checked manually and alternate victories are only allowed from the player's fifth turn onwards. Conditions intended for four-player games are filtered out for smaller games.

## Data hosting
`conditions.json` is the source of truth for the condition pool. Change its `version` when updating. The controller fetches it on load and uses the last saved validated copy if GitHub is unavailable. The active game uses a snapshot of the objectives to prevent surprise mid-game changes.

## Setup
1. Create a **public** GitHub repository named `MTG-Secret-Win-Conditions` under `Flamelord712`.
2. Upload these files.
3. Paste `controller.lua` into the Lua script of a generic Tabletop Simulator object (for example a block).
4. Save/load the object, then use its central buttons.

## Caveats
- This first version uses manual progress adjudication.
- TTS UI visibility is for normal private play; Lua scripts and save data may be inspectable.
- No dependency on the MTG Damage Controller, Encoder, or Life Tracker.
- These house-rule objectives are a starting draft and have not been exhaustively checked against every printed alternate-victory card or playtested for balance.
