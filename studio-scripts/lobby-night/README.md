# Lobby night, moon and working clock

Added by Claude (Nov 2026). Night applies to the lobby only; match maps keep their own lighting.

| Snapshot | Studio destination |
| --- | --- |
| `ClockTowerClient.client.lua` | StarterPlayer.StarterPlayerScripts.ClockTowerClient (LocalScript) |
| `MapAtmosphere.client.lua` | StarterPlayer.StarterPlayerScripts.MapAtmosphere (LocalScript), 4 lines marked `-- Claude:` |

**Clock** — the existing ClockTower face is unchanged in Studio; at runtime each hand is wrapped in an invisible centred pivot so it turns around the clock centre. Shows US Eastern time from the server clock (minute hand steps every second, hour hand smooth). A 3D tick-tock ("Clock Ticking [2 Ticks]", rbxassetid://8140501675) plays every 2 s in sync for all players, fading out by ~110 studs. Settings are attributes on `ClockTower.ClockFace`: `TickSoundId`, `TickVolume` (0.6), `UtcOffsetHours` (-5).

**Night** — data only, on `Workspace.Maps.TungSahurVillage` (read by MapAtmosphere):
LobbyClockTime 21 (moon 40° up behind/right of the station), LobbyBrightness 1.3, LobbyAmbient (52,62,86), LobbyOutdoorAmbient (70,86,124), LobbyExposureCompensation 0.1, LobbyFogColor (38,50,76), LobbyFogStart 300, LobbyFogEnd 3200 (pushed out for the distant mountains), LobbyEnvironmentDiffuseScale 0.35, LobbyEnvironmentSpecularScale 0.25, LobbyShadowSoftness 0.4, LobbyAtmosphere Density 0.33 / Offset 0.12 / Color (98,118,160) / Decay (44,56,92) / Glare 0 / Haze 1.4, LobbyBloomIntensity 0.55, LobbyBloomThreshold 1.4, LobbySkyMoonAngularSize 24 (VillageSkyMoonAngularSize keeps 10).
The original daytime values are stored as JSON in the map attribute `ClaudeLobbyDayBackup`.

**Lamps** — WarmLantern lights 1.7 brightness / 15 range, TargetLaneLantern 1.6 / 22, courtyard fill 0.5 / 22, floodlights 0.25, clock light 0.9 / 10. Each changed light keeps its original values in `ClaudeOrigBrightness` / `ClaudeOrigRange` attributes.

Verified in Studio (Nov 10 2026): hands move correctly, tick sound loads (2.02 s) and plays near the tower, night look checked with screenshots.
