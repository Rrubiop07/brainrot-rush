# Cappuccino Assassino's Moonlit Town (added by Claude, Nov 2026)

Studio location: `ServerStorage.CappuccinoTownBuilder` (ModuleScript). It builds the arena into
`Workspace.CappuccinoMoonlitTown.ClaudeTown` and writes `PlayerSpawns` (9) and `EnemySpawns` (20)
folders next to it, in the same format as `Maps.TungSahurVillage`.

Rebuild from the command bar:

    require(game.ServerStorage.CappuccinoTownBuilder).Build()

Layout (studs): entrance gate and player spawns at the south end (z ~175), plank main street
(x 2489..2511) into a stone courtyard (x 2457..2543, z -50..54), on to the shrine plaza, torii and
moon at the north end. Two side alleys (x 2449 and 2551) loop from the entrance strip back to the
shrine plaza. Walls with invisible 60-stud barriers at x 2414/2586 and z -153/191.

The old procedural town is kept in `ServerStorage.CappuccinoMoonlitTown_ClaudeBackup`.
Night lighting comes from `StarterPlayerScripts.CappuccinoMapLighting` (unchanged).
The active arena (`ArenaFloor.MapModel`) still points at Tung Sahur's village; to use this map,
point it at `Workspace.CappuccinoMoonlitTown`.

Blossom park (Claude, Nov 17 2026): `ServerStorage.BlossomParkBuilder` turns the shrine plaza into a cherry
blossom park (grass floor, three dirt paths to the shrine, 26 cherry trees, fallen petals) in
`ClaudeTown.BlossomPark`. Run it again after any town rebuild:

    require(game.ServerStorage.BlossomParkBuilder).Build()
