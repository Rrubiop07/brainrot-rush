# Match UI: run over, downed / team wipe, turret timers (Claude, Nov 21 2026)

Repo copies of the Studio scripts behind Ronaldo's RUN OVER, YOU'RE DOWN and TEAM WIPED pictures.

| File | Studio location |
|---|---|
| RunResults.lua | StarterPlayer.StarterPlayerScripts.Client.Controllers.RunResults (old: ServerStorage.RunResultsClient_BeforeTicket) |
| DownedClient.client.lua | StarterPlayer.StarterPlayerScripts.DownedClient (old: ServerStorage.DownedClient_BeforeTickets) |
| DownedService.lua | ServerScriptService.Server.Services.DownedService (old: ServerStorage.DownedService_BeforeKnocked) |
| Ring.lua | StarterPlayer.StarterPlayerScripts.Client.UI.Ring |
| GadgetTimers.client.lua | StarterPlayer.StarterPlayerScripts.GadgetTimers |

## Going down
- **Teammate still standing → KNOCKED.** You sit on the ground (Roblox's sit animation, lower hip height), keep your gun
  and can shoot. A countdown ring shows over your head (orange, red in the last 3 s, green while someone revives you).
  A second later the YOU'RE DOWN ticket shows at the bottom of the screen.
- **Last one standing → RAGDOLL.** The body goes limp (the place uses Roblox's AnimationConstraint avatar joints: they
  are switched off so the built-in ball sockets take over; the root joint stays on). A second after the team wipe
  starts, the TEAM WIPED ticket shows in the middle.
- **BACK TO LOBBY NOW** = the `GiveUpDowned` Shop action (eliminates you). When everyone has given up the wipe window
  ends at once.
- The Robux buttons use the existing SelfRevive (25) / TeamRevive (100) products; their product ids are still 0, so
  they say "ROBUX ITEMS AREN'T SET UP YET" until real developer products are made.

## Turret lifetime
Classes.Turret gains a `Duration` stat: 45 / 90 / 140 / 200 / 260 s by level. GearService sets `Lifetime` and
`ExpiresAt` on each placed turret; GadgetTimers draws the ring over it.

## Images (uploaded from ~/Documents/BrainrotRushModels)
team 103765349117294, train_orange 114343157096536, train_dark 89021147879518, track 90218870231966,
flag 128301293425005, crosshair 78652615663431, star 91459948308002, hash 79992277991109.

## Also changed in Studio (no full repo copy)
- **MatchHUD:** the AUDIO button is now a gear named Settings, with AUDIO and GRAPHICS tabs; the graphics tab has 4 cards
  (ULTRA / HIGH / BALANCED / PERFORMANCE) and shows your FPS. See ../settings/.
- **GearService:** sets `Lifetime` / `ExpiresAt` on placed turrets.
- **Classes:** the turret's `Duration` stat and its "Lasts (s)" label.
- **Data:** `settings.graphicsMode = 1`.
- **BrainrotWaveConfig:** `MaxWaves = 60` (the run used to stop after wave 40). See ../uvanito/.

## Ticket shape (Nov 21, ticket fix brief)
All three cards use `TicketFrame` (Client.UI.TicketFrame, image 119086517560897 drawn by art/make_ticket_frame.py):
a transparent nine-sliced top half plus the same image turned 180 degrees for the bottom. The round side notches are
cut out (the scene shows through), the corners have a small step, and a bold dark-teal line, a cream gap and a thin
teal line follow the whole outline. RUN OVER's header is one centred row (track, title, track) sized from the title's
text width with an 18 gap each side; tracks shorten on narrow screens (56) and hide below 24. The return countdown and
the team-wipe countdown each have their own row under the last button. Studio QA: set the attribute `TestViewport`
(Vector2) on the RunResults or DownedScreens ScreenGui to lay the cards out as if on that screen size.
