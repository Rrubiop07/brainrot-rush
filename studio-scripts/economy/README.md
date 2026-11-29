# Coins and enemy targeting (Claude, Nov 21 2026, Ronaldo)

## Coins (ReplicatedStorage.Shared.Config.Economy)
- **Wave clear:** every cleared wave pays Coins to everyone still in the run (RoundManager, right after
  "Wave N cleared"; the reward existed in the config but nothing paid it). `WaveClear.CoinTiers`:
  waves 1-9 150, 10-19 300, 20-29 500, 30-39 1,000, 40 on 5,000. A "WAVE N CLEARED +X COINS" notice shows.
- **Kills** (`KillCoins.ByKind`, by enemy model name): Frigo Camelo 10, Uvanito 30, Crocodilo 50, Udin Din Din Dun 75,
  Cappuccino Assassino 100, Bombardiro Crocodilo (wave 25 planes) 150. Anything else: `Default` (2).
- **Bosses** (`BossByWave` / `BossByKind`): Lirili Larila (wave 20) 1,000, Brr Brr Patapim (40) 2,500,
  La Vaca Saturnita (60) 5,000; 10,000 is set for wave 80 as a placeholder for the next boss.

## Targeting
- `GadgetTargets.lua` (ServerScriptService.GadgetTargets): turrets (`Item == "Turret"`) are never targets; barricades
  and other gadgets still are.
- Downed players are not targets: each Brainrot behaviour's `eligible()` (Uvanito, Rimbombo, Lirili, Crocodilo, Udin,
  Saturnita, Roster, AirRaid, Cappuccino, PatapimBoss) and EnemyService's `getTarget` now also need
  `character:GetAttribute("Downed") ~= true`. EnemyAI already skipped downed players. Repo copies patched where they
  exist (uvanito/, lirili/, crocodilo/, udin/, saturnita/); Rimbombo, Roster, AirRaid, Cappuccino and PatapimBoss have
  no repo copy, the same one line was added in Studio.

## Backpack and bank (Nov 21)
- The **bank** is the saved `data.coins`; the **backpack** starts at 0 when a player's character enters a run and
  counts what they earn in it. During the run the HUD's Coins (player attribute `Coins`) show the backpack and buying
  in the match spends from it; in the lobby `Coins` is the bank. Attributes: `Coins`, `BankCoins`, `RunCoins`.
- Every earned Coin also goes straight into the bank, so nothing is lost if a player leaves mid-run. At the results
  (RoundManager) `EconomyService.endAllRuns()` empties every backpack: "+N COINS SAVED TO YOUR BANK".
- Robux Coin packs and refunds (PurchaseService) go to the bank only (`addCoins(..., nil, true)`).
- `EconomyService.lua` here is the full Studio copy. DataService.RefreshSummary now sets `BankCoins = data.coins` and
  `Coins = RunCoins or data.coins` (2 lines); PurchaseService's two addCoins calls pass `toBank = true`.

## Owner test access (Nov 29)
Ronaldo: "give me access to weapons and classes, max everything for testing". The owner account (72856054) was on
DataService's `starterTestAccounts` list, which loads a separate fresh "starter" save and switches off the founder
unlocks. It's off the list again (Multiplified, 197962050, stays on it), so the owner loads their real save and gets,
on every join: every gun (FounderUnlocks), every class item at its max level (DataService MAX_CLASS_USER_ID) and
level 1000 (PlayerProgression). Tested in Studio: 18 guns owned, all 8 class items at level 5, level 1000.
