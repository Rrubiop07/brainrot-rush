# Tommy Gun and Silenced Pistol (Claude, Nov 17 2026)

- `tommygun/TommyGunBuilder.lua` -> `ServerStorage.TommyGunBuilder` (Assault Rifle template; drum faces the shooter).
  Config: `tommygun/TommyGun.config.lua` -> `ReplicatedStorage.WeaponConfigs.TommyGun` (24 dmg, 10/s, 50-round drum).
- `silenced-pistol/SilencedPistolBuilder.lua` -> `ServerStorage.SilencedPistolBuilder` (Golden Deagle template,
  silenced shot sound rbxassetid://138728682241099 from the Roblox library, no muzzle flash).
  Config: `silenced-pistol/SilencedPistol.config.lua` (40 dmg, 15 rounds, one shot per click).

Purchase order (Shared.Config.Economy, edited in Studio only): each new gun takes the next slot's price and every
later gun moves up one step. Now: ... DualGlocks 2,800, SilencedPistol 3,800, ShotgunRevolver 5,000, AssaultRifle 6,500,
SniperRifle 8,500, TommyGun 9,500, PaintballMarker 11,000, Revolver 14,000, AutoShotgun 18,000, Minigun 25,000,
GoldenDeagle 32,000, Zapotron 40,000. LoadoutService and MatchHUD (Studio only) list both guns.

Also in Studio only: the index "new Brainrot" pop-up waits for `IndexLoaded` (set by PlayerProgression after the
saved index is applied), so a rejoin never replays pop-ups for Brainrots already found. In Studio every playtest uses
an empty test profile, so first kills still show the pop-up there.
