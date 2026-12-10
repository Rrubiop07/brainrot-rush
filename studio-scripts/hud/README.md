
## XP bar and Coin pill kept on screen (Claude, Nov 21 2026)
Ronaldo: "move the XP and coins a bit down, it's almost off the screen" (a screen with a smaller Roblox top bar).
On desktop the XP bar sits up in the top bar at canvas y = -48 and the wave bubble at -36. Studio's MatchHUD
`relayout()` now clamps both so their top is never higher than 16 px below the real top of the screen:
`topRoom = (16 - GuiService:GetGuiInset().Y) / canvasScale`, `xpTop = math.max(-48, topRoom)`, and the HUD gets the
attributes `XPTop` / `TopRoom`. EconomyHUD's `layout()` places the Coin pill (and BEST WAVE) from `XPTop` instead of
a fixed -48. (The MatchHUD.client.lua in this folder is an older copy; these lines are only in Studio.)

## Left button column centred (Claude, Nov 22 2026)
Ronaldo: "move the buttons on the left down, centre it, the brainrot counter is being overlapped". MatchHUD's per-frame
menu loop now centres the 4 slots on the middle of the screen (desktop: `UDim2.new(0, 20, 0.5, -169 + (k - 1) * 86)`;
lobby = Weapons, Classes, Index, Settings; match = Weapons, the health heart, Classes, Settings). Phones: the lobby
column starts at 79, the match column at 130 (under the health panel). Studio only (the repo MatchHUD is an old copy).

## BOARD THE TRAIN title fits (Claude, Dec 10 2026)
The card's title box was 200 wide at a fixed size, so "BOARD THE TRAIN" ran past the button. MatchHUD now makes the
title TextScaled with a UITextSizeConstraint at its normal size, and the box is 228 wide when there's no tick
(186 next to the ON BOARD tick). Studio only (the repo MatchHUD is an old copy).
