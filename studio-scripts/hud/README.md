
## XP bar and Coin pill kept on screen (Claude, Nov 21 2026)
Ronaldo: "move the XP and coins a bit down, it's almost off the screen" (a screen with a smaller Roblox top bar).
On desktop the XP bar sits up in the top bar at canvas y = -48 and the wave bubble at -36. Studio's MatchHUD
`relayout()` now clamps both so their top is never higher than 16 px below the real top of the screen:
`topRoom = (16 - GuiService:GetGuiInset().Y) / canvasScale`, `xpTop = math.max(-48, topRoom)`, and the HUD gets the
attributes `XPTop` / `TopRoom`. EconomyHUD's `layout()` places the Coin pill (and BEST WAVE) from `XPTop` instead of
a fixed -48. (The MatchHUD.client.lua in this folder is an older copy; these lines are only in Studio.)
